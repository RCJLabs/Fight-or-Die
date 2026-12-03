import assert from 'node:assert/strict';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';

import * as Matchup from '../src/engine/matchup.js';
import { buildSingleHtml, bundle } from '../tools/build-single.js';

const path = (p) => fileURLToPath(new URL(`../${p}`, import.meta.url));

test('the bundled engine plays fights identically to the ES modules', () => {
  const bundled = new Function(`return ${bundle(path('src/engine/matchup.js'))}`)();
  for (const [a, b] of [
    ['samurai', 'knight'],
    ['roman', 'aztec'],
    ['viking', 'spartan'],
  ]) {
    const opts = { n: 30, round: 6, seed: `bundle:${a}` };
    assert.deepEqual(bundled.runDraftedMatchup(a, b, opts), Matchup.runDraftedMatchup(a, b, opts));
  }
});

test('the single-file build is self-contained and its script parses', () => {
  const { html } = buildSingleHtml();
  assert.ok(!/\s(src|href)=/.test(html), 'no external files referenced');
  assert.ok(!/type="module"/.test(html), 'no module scripts (they fail on file://)');
  const scripts = [...html.matchAll(/<script>([\s\S]*?)<\/script>/g)];
  assert.equal(scripts.length, 1);
  assert.doesNotThrow(() => new Function(scripts[0][1]), 'bundle parses');
});
