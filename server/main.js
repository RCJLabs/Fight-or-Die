#!/usr/bin/env node
/**
 * Runs the online server: `npm run server` (Node 22.13+, no dependencies).
 *
 *   PORT     where it listens (default 8787)
 *   DB_PATH  the SQLite file (default server/data/fight-or-die.db)
 *
 * The server must run the same commit as the game it serves: it replays
 * runs with src/engine, and refuses clients whose rules stamp differs.
 */
import { mkdirSync } from 'node:fs';
import { createServer } from 'node:http';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { createApp } from './app.js';
import { openStore } from './store.js';

const here = dirname(fileURLToPath(import.meta.url));
const port = Number(process.env.PORT) || 8787;
// ':memory:' keeps nothing: for trying it out and tests.
const dbPath = process.env.DB_PATH === ':memory:' ? ':memory:' : resolve(process.env.DB_PATH || `${here}/data/fight-or-die.db`);
if (dbPath !== ':memory:') mkdirSync(dirname(dbPath), { recursive: true });

const store = openStore(dbPath);
const server = createServer(createApp(store));
server.listen(port, () => console.log(`Fight or Die server on http://localhost:${port} (database ${dbPath})`));

for (const sig of ['SIGINT', 'SIGTERM']) {
  process.on(sig, () => {
    server.close();
    store.close();
    process.exit(0);
  });
}
