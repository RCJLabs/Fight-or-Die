import assert from 'node:assert/strict';
import { test } from 'node:test';
import { CUSTOMS } from '../src/data/customs.js';
import { DAILY_DECK_FROM, MUTATOR_IDS, MUTATORS } from '../src/data/mutators.js';
import { WARRIOR_IDS } from '../src/data/warriors.js';
import { playRound } from '../src/engine/bot.js';
import { simulateFight } from '../src/engine/combat.js';
import { decodeFight, encodeFight } from '../src/engine/replay.js';
import { logLines } from '../src/engine/report.js';
import { createRun, dailyMutator, dayNumber, toBuild } from '../src/engine/run.js';
import { createRng } from '../src/engine/rng.js';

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
  for (const mutator of ['trial', 'first-blood']) {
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
  const day = (k) => {
    const n = dayNumber(DAILY_DECK_FROM) + k;
    // Back to "YYYY-MM-DD" by search: the test may use Date.
    return new Date(n * 86400000).toISOString().slice(0, 10);
  };
  assert.equal(day(0), DAILY_DECK_FROM);
  const n = MUTATOR_IDS.length;
  const seq = Array.from({ length: n * 30 }, (_, k) => dailyMutator(day(k)));
  for (let k = 0; k < seq.length; k += n) assert.equal(new Set(seq.slice(k, k + n)).size, n, `the deal from day ${k}`);
  for (let k = 1; k < seq.length; k++) assert.notEqual(seq[k], seq[k - 1], `day ${k} repeats`);
});
