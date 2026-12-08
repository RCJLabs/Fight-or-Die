import assert from 'node:assert/strict';
import { test } from 'node:test';
import { CHAMPIONS } from '../src/data/champions.js';
import { ERAS, ERA_IDS } from '../src/data/eras.js';
import { MUTATOR_IDS, MUTATORS } from '../src/data/mutators.js';
import { WARRIORS } from '../src/data/warriors.js';
import { opponentFor, playRun } from '../src/engine/bot.js';
import { RIVAL_SEATS, createDraft, pickable } from '../src/engine/lobby.js';
import { championsForRun, dailyMutator, dayNumber, eraWarriors } from '../src/engine/run.js';
import { replayRun } from '../src/engine/verify.js';

const twists = ERA_IDS.map((era) => `era-${era}`);

test('eras: each has real warriors, enough for a draft, and a twist that brings it', () => {
  for (const era of ERA_IDS) {
    const { warriors } = ERAS[era];
    assert.ok(warriors.every((w) => WARRIORS[w]), era);
    assert.equal(new Set(warriors).size, warriors.length, era);
    assert.ok(warriors.length >= RIVAL_SEATS.length + 1, `${era}: a warrior for every seat`);
    assert.equal(MUTATORS[`era-${era}`].effect.era, era);
    assert.deepEqual(new Set(eraWarriors(`era-${era}`)), new Set(warriors));
  }
  assert.equal(eraWarriors('plunder'), null);
  assert.equal(eraWarriors(null), null);
});

test('eras: the draft offers only the era’s warriors, every one yours to pick; a nemesis of another age stays away', () => {
  for (const m of twists) {
    const era = eraWarriors(m);
    for (let i = 0; i < 20; i++) {
      const d = createDraft(`era-draft:${m}:${i}`, ['viking'], null, m);
      assert.ok(d.offered.every((w) => era.includes(w)), m);
      assert.equal(d.offered.length, Math.min(era.length, 10));
      assert.equal(d.locked, undefined);
      assert.equal(d.mutator, m);
      assert.ok(pickable(d).length > 0);
    }
  }
  const zulu = { name: 'Nem', style: 'steady', warriorId: 'zulu' };
  const away = createDraft('era-nemesis', null, zulu, 'era-ancient');
  assert.ok(!Object.values(away.rivals).some((r) => r.nemesis) && !Object.values(away.picks).includes('zulu'));
  const here = createDraft('era-nemesis', null, zulu, 'era-gunpowder');
  assert.ok(Object.values(here.rivals).some((r) => r.nemesis && r.name === 'Nem'));
  // Other twists draw the same draft as none.
  for (const m of MUTATOR_IDS.filter((id) => !twists.includes(id))) {
    assert.deepEqual(createDraft('same', ['viking', 'knight'], zulu, m), createDraft('same', ['viking', 'knight'], zulu));
  }
});

test('eras: a run meets only the era’s warriors, rivals, champions and bots alike, and replays as the server checks it', () => {
  for (const [k, m] of twists.entries()) {
    const era = eraWarriors(m);
    for (let i = 0; i < 3; i++) {
      const run = playRun(`era-run:${k}:${i}`, 'smart', ['viking'], { mutator: m, log: true });
      assert.ok(era.includes(run.warriorId), m);
      for (const h of run.history) assert.ok(era.includes(h.opponent), `${m}: met ${h.opponent}`);
      const { loot, final } = championsForRun(run);
      for (const id of [...loot, final]) assert.ok(era.includes(CHAMPIONS[id].warriorId) && CHAMPIONS[id].warriorId !== run.warriorId);
      const check = replayRun({ seed: run.seed, unlocked: ['viking'], warriorId: run.warriorId, log: run.log, mutator: m });
      assert.ok(check.ok, check.error);
      assert.deepEqual([check.run.wins, check.run.losses, check.run.lives], [run.wins, run.losses, run.lives]);
    }
    for (let round = 1; round <= 6; round++) assert.ok(era.includes(opponentFor(`era-opp:${m}`, round, null, 0, m).warriorId));
  }
});

test('eras: the daily deals them from 31 December, the munus’s first round of days untouched', () => {
  const date = (n) => new Date(n * 86400000).toISOString().slice(0, 10);
  const days = (from, n) => Array.from({ length: n }, (_, k) => dailyMutator(date(dayNumber(from) + k)));
  // 22–30 December, as dealt once the munus joined.
  assert.deepEqual(days('2026-12-22', 9), ['blood-moon', 'plunder', 'missiles', 'veterans', 'holmgang', 'munus', 'first-blood', 'unarmored', 'trial']);
  // Then every twist once in each run of as many days, never twice running.
  const deal = days('2026-12-31', MUTATOR_IDS.length);
  assert.deepEqual(new Set(deal), new Set(MUTATOR_IDS));
  assert.notEqual(deal[0], 'trial');
  const next = days('2026-12-31', MUTATOR_IDS.length * 3);
  for (let i = 1; i < next.length; i++) assert.notEqual(next[i], next[i - 1]);
});
