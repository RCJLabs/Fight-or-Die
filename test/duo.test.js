import assert from 'node:assert/strict';
import { test } from 'node:test';

import { DUO_RULES } from '../src/data/duo.js';
import { WARRIOR_IDS } from '../src/data/warriors.js';
import * as Duo from '../src/engine/duo.js';
import * as Run from '../src/engine/run.js';

const res = (winner, blood, dead = {}) => ({
  winner,
  final: { a: { blood: blood[0] }, b: { blood: blood[1] } },
  events: Object.entries(dead).map(([who, cause]) => ({ type: 'death', who, cause })),
});

test('duo: the offer is seeded, in roster order, with enough you can pick', () => {
  const a = Duo.duoOffer('duo:offer');
  assert.deepEqual(a, Duo.duoOffer('duo:offer'));
  assert.equal(a.length, DUO_RULES.offered);
  assert.deepEqual(a, WARRIOR_IDS.filter((w) => a.includes(w)));
  const few = WARRIOR_IDS.slice(0, 4);
  for (let i = 0; i < 20; i++) {
    const o = Duo.duoOffer(`duo:offer:${i}`, few);
    assert.ok(o.filter((w) => few.includes(w)).length >= DUO_RULES.minOpen, o.join());
  }
});

test('duo: two duels decide the round; a split goes on blood left', () => {
  assert.equal(Duo.teamOutcome([res('a', [50, 0]), res('a', [10, 0])]).outcome, 'win');
  assert.equal(Duo.teamOutcome([res('b', [0, 90]), res('b', [0, 5])]).outcome, 'loss');
  // 1-1: 60 + 0 left against 0 + 40.
  const split = Duo.teamOutcome([res('a', [60, 0], { b: 'killed' }), res('b', [0, 40], { a: 'killed' })]);
  assert.deepEqual(split, { outcome: 'win', score: [1, 1], blood: [60, 40] });
  // The killed keep no blood; the yielded keep theirs.
  assert.equal(Duo.bloodLeft(res('b', [30, 50], { a: 'killed' }), 'a'), 0);
  assert.equal(Duo.bloodLeft(res('b', [30, 50], { a: 'yielded' }), 'a'), 30);
  // A draw counts half: a win and a draw wins.
  assert.equal(Duo.teamOutcome([res('a', [5, 0]), res(null, [1, 99])]).outcome, 'win');
  assert.equal(Duo.teamOutcome([res(null, [20, 20]), res(null, [20, 20])]).outcome, 'draw');
});

test('duo: a run plays to its end, the pair two warriors, the partner growing', () => {
  const run = Duo.createDuoRun('viking', 'samurai', 'duo:run');
  assert.throws(() => Duo.createDuoRun('viking', 'viking', 'x'));
  let lastPartner = 0;
  let rounds = 0;
  while (run.status === 'shopping' && rounds < 30) {
    const pair = Duo.pairFor(run);
    assert.notEqual(pair[0].warriorId, pair[1].warriorId);
    const partner = Duo.partnerOf(run);
    assert.equal(partner.warriorId, 'samurai');
    const kit = Object.values(partner.build.loadout).filter(Boolean).length + partner.build.perks.length;
    assert.ok(kit >= lastPartner, `round ${run.round}: the partner's build doesn't shrink`);
    lastPartner = kit;
    const champ = Run.championRound(run);
    const before = { lives: run.lives, wins: run.wins };
    const { fights, team } = Duo.playDuoRound(run, rounds % 2);
    // A champion is always yours.
    if (champ) assert.ok(fights[0].opponent.champion);
    else assert.deepEqual(fights[0].opponent, pair[rounds % 2]);
    assert.equal(fights[1].build.warriorId, 'samurai');
    const h = run.history.at(-1);
    assert.equal(h.outcome, team.outcome);
    assert.deepEqual(h.duo.blood, team.blood);
    if (!champ && team.outcome === 'loss') assert.equal(run.lives, before.lives - 1);
    if (!champ && team.outcome === 'win') assert.equal(run.wins, before.wins + 1);
    rounds++;
  }
  assert.notEqual(run.status, 'shopping');
});

test('duo: rounds are deterministic', () => {
  const play = () => {
    const run = Duo.createDuoRun('knight', 'mongol', 'duo:det');
    const out = [];
    for (let i = 0; i < 4 && run.status === 'shopping'; i++) {
      const { fights, team } = Duo.playDuoRound(run, 1);
      out.push([team.outcome, ...fights.map((f) => [f.opponent.warriorId, f.result.ticks, f.result.winner])]);
    }
    return out;
  };
  assert.deepEqual(play(), play());
});
