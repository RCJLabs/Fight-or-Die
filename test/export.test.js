import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';

import { exportAll } from '../tools/export-godot.js';

// The Godot port is checked against these files. If this fails after a rules
// or data change, run `npm run export:godot` and commit the result.
test('Godot data and golden fixtures match the engine', () => {
  for (const [path, text] of Object.entries(exportAll())) {
    let committed;
    try {
      committed = readFileSync(new URL(`../${path}`, import.meta.url), 'utf8');
    } catch {
      assert.fail(`${path} is missing. Run npm run export:godot`);
    }
    // Compared as parsed JSON, so line-ending conversion on Windows checkouts doesn't matter.
    assert.deepEqual(JSON.parse(committed), JSON.parse(text), `${path} is stale. Run npm run export:godot`);
  }
});
