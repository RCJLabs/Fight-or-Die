import assert from 'node:assert/strict';
import { test } from 'node:test';

import { MOUNT_IDS, MOUNT_OF, MOUNTS } from '../src/data/mounts.js';
import { WARRIORS } from '../src/data/warriors.js';
import { draftBot } from '../src/engine/bot.js';
import { simulateFight } from '../src/engine/combat.js';

const drafted = (id, round, seed) => draftBot(id, round, seed, 'smart').build;

test('horses: each belongs to a warrior who fought mounted, one each', () => {
  for (const id of MOUNT_IDS) {
    assert.ok(WARRIORS[MOUNTS[id].warrior], id);
    assert.equal(MOUNT_OF[MOUNTS[id].warrior], id);
    assert.ok(MOUNTS[id].note, `${id} has a note`);
  }
});

test('horses: a rider charges or gets down, once, by the horse’s tick; fights stay deterministic', () => {
  let charges = 0;
  let braced = 0;
  for (let i = 0; i < 120; i++) {
    const id = Object.keys(MOUNT_OF)[i % MOUNT_IDS.length];
    const A = { ...drafted(id, 3 + (i % 7), `horse:${i}:a`), mount: MOUNT_OF[id] };
    const B = drafted(['viking', 'zulu', 'roman', 'aztec', 'landsknecht'][i % 5], 3 + (i % 7), `horse:${i}:b`);
    const r = simulateFight(A, B, `horse:${i}`);
    assert.deepEqual(simulateFight(A, B, `horse:${i}`), r, 'same fight twice');
    const off = r.events.filter((e) => e.who === 'a' && (e.type === 'charge' || e.type === 'dismount'));
    if (r.ticks >= (MOUNTS[A.mount].ticks ?? 1) && r.events.every((e) => e.type !== 'death' || e.t >= (MOUNTS[A.mount].ticks ?? 1)))
      assert.equal(off.length, 1, `fight ${i}: off the horse exactly once`);
    for (const e of off) assert.ok(e.t <= (MOUNTS[A.mount].ticks ?? 1), `fight ${i}: by the horse's tick`);
    for (const e of r.events.filter((x) => x.type === 'charge')) {
      charges++;
      if (e.braced) braced++;
      else assert.ok(r.events.some((x) => x.type === 'attack' && x.t === e.t && x.charge), 'an unbraced charge strikes');
    }
  }
  assert.ok(charges > 40, `${charges} charges`);
  assert.ok(braced > 0 && braced < charges, `${braced} of ${charges} braced`);
});

test('horses: no horse in a duel custom, and a build without one fights as before', () => {
  const A = drafted('knight', 6, 'horse:custom:a');
  const B = drafted('viking', 6, 'horse:custom:b');
  const on = simulateFight({ ...A, mount: 'destrier' }, B, 'horse:custom', { custom: 'holmgang' });
  const off = simulateFight(A, B, 'horse:custom', { custom: 'holmgang' });
  assert.deepEqual(on.events, off.events);
  assert.ok(!simulateFight(A, B, 'horse:plain').events.some((e) => e.type === 'charge' || e.type === 'dismount'));
});
