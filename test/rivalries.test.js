import assert from 'node:assert/strict';
import { test } from 'node:test';
import { checkAchievements } from '../src/engine/achievements.js';
import { createRun } from '../src/engine/run.js';
import { createProfile } from '../src/engine/unlocks.js';
import { RIVALRIES, RIVALRY_RULES, rivalryOf } from '../src/data/rivalries.js';
import { WARRIORS } from '../src/data/warriors.js';

test('rivalries: real warriors, one story per pair, that fits the VS card', () => {
  const seen = new Set();
  for (const r of RIVALRIES) {
    const key = [r.a, r.b].sort().join('|');
    assert.ok(WARRIORS[r.a] && WARRIORS[r.b] && r.a !== r.b, key);
    assert.ok(!seen.has(key), `${key} twice`);
    seen.add(key);
    assert.ok([r.a, r.b].includes(r.won), `${key}: won by ${r.won}`);
    assert.match(r.battle, /\d/, `${key}: the battle has a date`);
    assert.ok(r.text.length <= RIVALRY_RULES.textMax, `${key}: ${r.text.length} characters`);
    assert.match(r.text, /[.!?”]$/, `${key} ends a sentence`);
    assert.doesNotMatch(JSON.stringify(r), /'/, `${key} has a straight quote`);
    assert.equal(rivalryOf(r.b, r.a), r);
  }
  assert.equal(rivalryOf('zulu', 'mongol'), null);
});

test('rivalries: winning one earns History repeats or Rewrite history, as the side that won or lost', () => {
  const play = (you, them, outcome, profile = createProfile()) => {
    const run = createRun(you, `rival:${you}:${them}`);
    run.history.push({ round: 1, outcome, opponent: them });
    return checkAchievements(profile, run, { outcome, blood: 50, ticks: 9 });
  };
  assert.ok(play('mamluk', 'mongol', 'win').includes('history-repeats'));
  assert.ok(!play('mamluk', 'mongol', 'win').includes('rewrite-history'));
  assert.ok(play('mongol', 'mamluk', 'win').includes('rewrite-history'));
  assert.ok(!play('mongol', 'mamluk', 'win').includes('history-repeats'));
  for (const [you, them, outcome] of [['mongol', 'mamluk', 'loss'], ['mongol', 'mamluk', 'draw'], ['zulu', 'mongol', 'win']]) {
    const got = play(you, them, outcome);
    assert.ok(!got.includes('history-repeats') && !got.includes('rewrite-history'), `${you} v ${them}, ${outcome}: ${got}`);
  }
});
