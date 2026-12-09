import assert from 'node:assert/strict';
import { test } from 'node:test';

import { ITEMS } from '../src/data/items/index.js';
import { STAND_RULES } from '../src/data/laststand.js';
import { WARRIOR_IDS } from '../src/data/warriors.js';
import { simulateFight } from '../src/engine/combat.js';
import * as Stand from '../src/engine/laststand.js';
import { decodeFight, encodeFight } from '../src/engine/replay.js';

/** Plays a stand to its end: the dearest spoils taken, tactics changed once. */
function playOut(stand) {
  Stand.setTactic(stand, 'tempo', 'patient');
  while (stand.status !== 'over') {
    if (stand.status === 'spoils') {
      if (stand.history.length % 2) Stand.leave(stand);
      else Stand.take(stand, 0);
    } else Stand.fight(stand);
  }
  return stand;
}

test('last stand: a day deals one warrior and the same foes, stronger as they come', () => {
  const day = '2027-02-03';
  const w = Stand.standWarrior(day);
  assert.ok(WARRIOR_IDS.includes(w));
  assert.equal(Stand.createStand(day).warriorId, w);
  assert.deepEqual(Stand.createStand(day), Stand.createStand(day));
  assert.deepEqual(Stand.standFoe(Stand.standSeed(day), 3), Stand.standFoe(Stand.standSeed(day), 3));
  for (let i = 1; i < 40; i++) assert.ok(Stand.foeRound(i) >= Stand.foeRound(i - 1) && Stand.foeRound(i) <= STAND_RULES.lastFoe);
  const days = new Set(Array.from({ length: 30 }, (_, i) => Stand.standWarrior(`2027-03-${String(i + 1).padStart(2, '0')}`)));
  assert.ok(days.size > 10, 'the days deal many warriors');
});

test('last stand: a fight carries blood and wounds, healed a little; a win offers spoils; a loss ends it', () => {
  const s = Stand.createStand('2027-02-04');
  assert.equal(Stand.take(s, 0).ok, false);
  let sawSpoils = false;
  while (s.status !== 'over') {
    if (s.status === 'spoils') {
      sawSpoils = true;
      assert.equal(Stand.fight(s).ok, false, 'the spoils first');
      const e = s.offer[0];
      assert.equal(Stand.take(s, 0).ok, true);
      assert.deepEqual(s.loadout[ITEMS[e.id].slot], { id: e.id, q: e.q });
      continue;
    }
    const before = s.history.length;
    const { result } = Stand.fight(s);
    const h = s.history[before];
    if (h.outcome === 'loss') break;
    assert.equal(s.blood, Math.min(100, result.final.a.blood + STAND_RULES.heal.blood));
    for (const l of ['head', 'torso', 'arms', 'legs']) assert.equal(s.wounds[l], Math.max(0, result.final.a.wounds[l] - STAND_RULES.heal.wounds));
  }
  assert.equal(s.status, 'over');
  assert.equal(s.beaten, s.history.filter((h) => h.outcome !== 'loss').length);
  if (s.beaten > 0) assert.ok(sawSpoils || s.history.every((h) => h.outcome === 'draw'));
  // What's left goes into the next fight.
  const t = Stand.createStand('2027-02-04');
  Object.assign(t, { blood: 40, wounds: { head: 0, torso: 0, arms: 2, legs: 0 } });
  assert.deepEqual([Stand.standBuild(t).blood, Stand.standBuild(t).wounds], [40, { arms: 2 }]);
});

test('last stand: a fighter can start short of blood, and fight codes keep it', () => {
  const s = Stand.createStand('2027-02-05');
  const foe = Stand.standFoe(s.seed, 4).build;
  const whole = Stand.standBuild(s);
  const hurt = { ...whole, blood: 35, wounds: { arms: 1 } };
  const a = simulateFight(whole, foe, 'x');
  const b = simulateFight(hurt, foe, 'x');
  assert.notDeepEqual(a.events, b.events);
  assert.deepEqual(simulateFight(hurt, foe, 'x'), b);
  const code = encodeFight({ a: hurt, b: foe, seed: 'x' });
  const back = decodeFight(code).fight.a;
  assert.equal(back.blood, 35);
  assert.deepEqual(back.wounds, { arms: 1 });
  assert.equal(decodeFight(encodeFight({ a: whole, b: foe, seed: 'x' })).fight.a.blood, undefined);
});

test('last stand: a stand replays from its day and log, and lies fail', () => {
  const s = playOut(Stand.createStand('2027-02-06'));
  const r = Stand.replayStand({ date: '2027-02-06', log: s.log });
  assert.ok(r.ok, r.error);
  assert.deepEqual(r.stand, s);
  assert.equal(Stand.replayStand({ date: '2027-02-06', log: [['take', 0]] }).ok, false);
  assert.equal(Stand.replayStand({ date: '2027-02-06', log: [['fly']] }).ok, false);
  assert.equal(Stand.replayStand({ date: 'soon', log: [] }).ok, false);
  // Fighting on after the end fails.
  assert.equal(Stand.replayStand({ date: '2027-02-06', log: [...s.log, ['fight']] }).ok, false);
});
