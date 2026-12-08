import assert from 'node:assert/strict';
import { test } from 'node:test';
import { playRun } from '../src/engine/bot.js';
import { PLAYER, rivalFor } from '../src/engine/lobby.js';
import { PLAY_ON_MAX_ROUNDS, pairings, playOn, roundRobinOrder } from '../src/engine/playon.js';
import { RULES } from '../src/engine/run.js';

test('play on: the round robin pairs you with the rival rivalFor gives, and every seat with one other', () => {
  const run = playRun('playon:pairs', 'smart');
  const order = roundRobinOrder(run.lobby);
  for (let k = 0; k < 12; k++) {
    const p = pairings(order, k);
    assert.equal(Object.keys(p).length, 6);
    for (const [a, b] of Object.entries(p)) assert.equal(p[b], a);
    const round = k + 1 + (k >= 3 ? 1 : 0) + (k >= 6 ? 1 : 0); // rounds 4 and 8 are the champions'
    assert.equal(p[PLAYER], rivalFor(run.lobby, round).seat, `fight ${k}`);
  }
});

test('play on: your seat is your run, the rivals you met take the mirror, and the lobby is decided', () => {
  for (let i = 0; i < 40; i++) {
    const run = playRun(`playon:t:${i}`, i % 2 ? 'smart' : 'random', null, { mutator: i % 5 === 0 ? 'munus' : null });
    const t = playOn(run);
    const you = t.seats[PLAYER];
    assert.deepEqual([you.wins, you.losses, you.draws, you.crowned], [run.wins, run.losses, run.draws, !!run.crowned]);
    assert.equal(you.status, run.status === 'lost' ? 'out' : 'done');
    assert.ok(t.round < PLAY_ON_MAX_ROUNDS, 'decided before the rounds ran out');
    assert.ok(Object.values(t.seats).every((s) => s.status !== 'playing'));
    assert.deepEqual(new Set(t.places), new Set(Object.keys(t.seats)));
    for (const s of Object.values(t.seats)) {
      if (s.status === 'out') assert.equal(s.lives, 0);
      if (s.crowned) assert.ok(s.wins >= RULES.winsToFinish);
      assert.ok(s.wins <= RULES.winsToFinish);
    }
    // A crowned seat places first.
    const crowned = Object.values(t.seats).filter((s) => s.crowned).map((s) => s.seat);
    assert.deepEqual(t.places.slice(0, crowned.length).sort(), crowned.sort());
    for (const r of t.rounds) {
      const mine = r.fights.find((f) => f.a === PLAYER);
      const h = run.history.find((x) => x.round === r.round);
      if (h) {
        assert.equal(mine.outcome, h.outcome);
        if (!h.champion) assert.equal(mine.b, rivalFor(run.lobby, r.round).seat);
      }
      if (r.loot) assert.ok(r.fights.every((f) => f.a === PLAYER));
      // Nobody fights twice in a round.
      const fought = r.fights.flatMap((f) => [f.a, f.b]).filter((x) => run.lobby.rivals.some((rv) => rv.seat === x) || x === PLAYER);
      assert.equal(new Set(fought).size, fought.length, `round ${r.round}`);
    }
    assert.deepEqual(playOn(run), t, 'the same table every time');
  }
});

test('play on: a loss the crowd spares costs no life, rivals included', () => {
  let spared = 0;
  for (let i = 0; i < 20; i++) {
    const run = playRun(`playon:munus:${i}`, 'smart', null, { mutator: 'munus' });
    const t = playOn(run);
    for (const s of Object.values(t.seats)) {
      // Fights after a seat is out (you still meet them in your run) and the
      // final (it ends a run, win or lose) cost no life.
      const missio = t.rounds.filter((r) => r.round <= s.until).flatMap((r) => r.fights).filter((f) => f.b !== 'champion' && f.method === 'missio' && ((f.a === s.seat && f.outcome === 'loss') || (f.b === s.seat && f.outcome === 'win'))).length;
      spared += missio;
      const lost = s.losses - missio;
      if (s.seat !== PLAYER) assert.equal(s.lives, RULES.lives - lost, s.seat);
    }
  }
  assert.ok(spared > 0, 'some losses were spared');
});

test('play on: an era’s lobby meets only its era, field bots included', () => {
  const run = playRun('playon:era', 'smart', null, { mutator: 'era-americas' });
  const era = ['aztec', 'inca', 'conquistador', 'comanche', 'apache', 'haudenosaunee', 'tlingit'];
  const t = playOn(run);
  for (const s of Object.values(t.seats)) assert.ok(era.includes(s.warriorId));
  for (const f of t.rounds.flatMap((r) => r.fights)) if (f.fight) assert.ok(era.includes(f.fight.a.warriorId) && (f.b === 'champion' || era.includes(f.fight.b.warriorId)));
});
