import assert from 'node:assert/strict';
import { createServer } from 'node:http';
import { after, before, test } from 'node:test';
import { draftBot } from '../src/engine/bot.js';
import { createRng } from '../src/engine/rng.js';
import { decodeFight, encodeBuild } from '../src/engine/replay.js';
import { simulateFight } from '../src/engine/combat.js';
import { createApp } from '../server/app.js';
import { PICKS_RULES, badCalls, dealPicks, fightPick, scoreCalls } from '../server/picks.js';
import { openStore } from '../server/store.js';

/** A fake ghost pool: snapshot rows of bot builds, two to a player. */
function pool(n) {
  const out = [];
  const ids = ['viking', 'samurai', 'knight', 'aztec', 'zulu', 'roman'];
  for (let i = 0; i < n; i++) {
    const warriorId = ids[i % ids.length];
    const round = 5 + (i % 4);
    const { build } = draftBot(warriorId, round, `pool:${i}`, 'smart');
    out.push({ id: `s${i}`, player_id: `p${Math.floor(i / 2)}`, name: `P${Math.floor(i / 2)}`, warrior_id: warriorId, round, code: encodeBuild({ build, round }) });
  }
  return out;
}

test('picks: a day deals five matchups of different players’ builds, close in round, fought the same every time', () => {
  const rng = createRng('picks:deal');
  const day = dealPicks('2026-12-08', pool(24), () => rng.next());
  assert.equal(day.length, PICKS_RULES.count);
  const seen = new Set();
  for (const m of day) {
    assert.ok(m.a.ghost && m.b.ghost);
    assert.ok(Math.abs(m.a.round - m.b.round) <= PICKS_RULES.roundGap);
    for (const s of [m.a, m.b]) {
      assert.ok(!seen.has(s.code), 'a build plays once a day');
      seen.add(s.code);
    }
    const r = fightPick(m);
    assert.deepEqual(fightPick(m), r);
    // The code replays the same fight.
    const f = decodeFight(r.code);
    assert.ok(f.ok);
    const w = simulateFight(f.fight.a, f.fight.b, f.fight.seed, { arena: f.fight.arena }).winner;
    assert.equal(w === 'a' ? 'win' : w === 'b' ? 'loss' : 'draw', r.outcome);
  }
});

test('picks: a thin pool is filled with bots’ builds', () => {
  const rng = createRng('picks:thin');
  const day = dealPicks('2026-12-08', pool(3), () => rng.next());
  assert.equal(day.length, PICKS_RULES.count);
  assert.ok(day.some((m) => !m.a.ghost || !m.b.ghost));
  for (const m of day) assert.ok(fightPick(m));
  assert.equal(dealPicks('2026-12-08', [], () => rng.next()).length, PICKS_RULES.count);
});

test('picks: calls are checked and scored', () => {
  assert.ok(badCalls([]));
  assert.ok(badCalls(Array(5).fill({ w: 'c' })));
  assert.ok(badCalls(Array(5).fill({ w: 'a', how: 'iugula' })));
  assert.equal(badCalls(Array(5).fill({ w: 'a', how: 'killed' })), null);
  const results = [{ outcome: 'win', method: 'killed' }, { outcome: 'loss', method: 'decision' }, { outcome: 'draw', method: 'decision' },
    { outcome: 'win', method: 'bled out' }, { outcome: 'loss', method: 'killed' }];
  const calls = [{ w: 'a', how: 'killed' }, { w: 'b', how: '' }, { w: 'a', how: '' }, { w: 'b', how: 'bled out' }, { w: 'b', how: 'decision' }];
  const s = scoreCalls(calls, results);
  assert.equal(s.right, 3);
  assert.equal(s.hows, 1);
  assert.deepEqual(s.verdicts.map((v) => v.right), [true, true, false, false, true]);
});

let server;
let base;
let clock = Date.parse('2026-12-08T12:00:00Z');

before(async () => {
  server = createServer(createApp(openStore(':memory:'), { now: () => clock, random: () => 0.37 }));
  // Replays run between requests: a kept-alive socket mustn't time out
  // as the next request goes on it (ECONNRESET).
  server.keepAliveTimeout = 60000;
  await new Promise((ok) => server.listen(0, '127.0.0.1', ok));
  base = `http://127.0.0.1:${server.address().port}`;
});
after(() => server.close());

async function call(method, path, body, token) {
  const res = await fetch(base + path, {
    method,
    headers: { 'content-type': 'application/json', ...(token ? { authorization: `Bearer ${token}` } : {}) },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  return { ...(await res.json()), http: res.status };
}

test('server: the daily picks are the same for everyone, hide their results until you call, and rank the callers', async () => {
  const a = (await call('POST', '/v1/players', { name: 'Caller A' })).token;
  const b = (await call('POST', '/v1/players', { name: 'Caller B' })).token;
  const va = await call('GET', '/v1/picks/2026-12-08', undefined, a);
  const vb = await call('GET', '/v1/picks/2026-12-08', undefined, b);
  assert.equal(va.http, 200);
  assert.equal(va.matchups.length, PICKS_RULES.count);
  assert.deepEqual(va.matchups, vb.matchups, 'one deal a day');
  assert.equal(va.you, null);
  assert.ok(!JSON.stringify(va).includes('picks:2026'), 'no seed before calling');
  assert.equal((await call('GET', '/v1/picks/2026-12-08')).http, 401);
  assert.equal((await call('POST', '/v1/picks/2026-12-08', { calls: [{ w: 'a' }] }, a)).http, 400);
  // A calls a's side everywhere; B the other.
  const ra = await call('POST', '/v1/picks/2026-12-08', { calls: Array(5).fill({ w: 'a', how: 'killed' }) }, a);
  assert.equal(ra.http, 200);
  assert.equal(ra.results.length, 5);
  assert.equal(ra.right, ra.results.filter((r) => r.outcome === 'win').length);
  assert.equal(ra.streak, 1);
  assert.ok(ra.results.every((r) => r.code.startsWith('FOD-')));
  assert.equal((await call('POST', '/v1/picks/2026-12-08', { calls: Array(5).fill({ w: 'b' }) }, a)).http, 409, 'once a day');
  const rb = await call('POST', '/v1/picks/2026-12-08', { calls: Array(5).fill({ w: 'b' }) }, b);
  assert.equal(rb.right, rb.results.filter((r) => r.outcome === 'loss').length);
  assert.deepEqual(rb.results, ra.results, 'the same fights for everyone');
  assert.equal(rb.board.players, 2);
  const board = await call('GET', '/v1/picks/2026-12-08/board');
  assert.deepEqual(board.top.map((e) => e.right), [...board.top.map((e) => e.right)].sort((x, y) => y - x));
  // Your calls come back with the day, and a streak counts days in a row.
  assert.equal((await call('GET', '/v1/picks/2026-12-08', undefined, a)).you.right, ra.right);
  clock += 86400000;
  const next = await call('POST', '/v1/picks/2026-12-09', { calls: Array(5).fill({ w: 'a' }) }, a);
  assert.equal(next.streak, 2);
  assert.equal((await call('GET', '/v1/picks/2026-11-01', undefined, a)).http, 400, 'old days are closed');
  // All time: A's two days together.
  const all = await call('GET', '/v1/picks/alltime', undefined, a);
  assert.equal(all.players, 2);
  assert.equal(all.you.days, 2);
  assert.equal(all.you.right, ra.right + next.right);
  assert.deepEqual(all.top.map((e) => e.right), [...all.top.map((e) => e.right)].sort((x, y) => y - x));
});
