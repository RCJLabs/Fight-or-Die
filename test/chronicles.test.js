import assert from 'node:assert/strict';
import { test } from 'node:test';
import { CHAMPIONS } from '../src/data/champions.js';
import { CHRONICLE_RULES, CHRONICLES } from '../src/data/chronicles.js';
import { MASTERY } from '../src/data/kits.js';
import { WARRIORS } from '../src/data/warriors.js';

test('chronicles: every warrior has one, whole, with facts that fit the VS card', () => {
  assert.deepEqual(Object.keys(CHRONICLES).sort(), Object.keys(WARRIORS).sort());
  for (const [id, c] of Object.entries(CHRONICLES)) {
    for (const k of ['who', 'fought', 'myth', 'game']) {
      assert.equal(typeof c[k], 'string', `${id}.${k}`);
      assert.ok(c[k].length >= 60 && c[k].length <= 700, `${id}.${k} is ${c[k].length} characters`);
      assert.match(c[k], /[.!?”]$/, `${id}.${k} ends a sentence`);
    }
    assert.ok(c.facts.length >= 2 && c.facts.length <= 4, `${id} has ${c.facts.length} facts`);
    for (const f of c.facts) assert.ok(f.length <= CHRONICLE_RULES.factMax, `${id}: a fact of ${f.length} characters`);
    // The house style: typographic quotes and apostrophes, as in the items' notes.
    assert.doesNotMatch(JSON.stringify(c), /'/, `${id} has a straight quote`);
    // The champion's chapter is their note.
    assert.ok(Object.values(CHAMPIONS).some((ch) => ch.warriorId === id && ch.note), `${id} has a champion with a note`);
  }
});

test('chronicles: chapters open in order, at mastery levels that exist', () => {
  const levels = CHRONICLE_RULES.chapters.map((c) => c.level);
  assert.equal(levels[0], 0);
  assert.deepEqual([...levels].sort((a, b) => a - b), levels);
  for (const l of levels.slice(1)) assert.ok(MASTERY.levels.some((m) => m.level === l), `mastery ${l}`);
});
