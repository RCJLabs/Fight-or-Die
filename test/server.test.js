import assert from 'node:assert/strict';
import { createServer } from 'node:http';
import { rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { DatabaseSync } from 'node:sqlite';
import { after, before, test } from 'node:test';
import { playRun } from '../src/engine/bot.js';
import { simulateFight } from '../src/engine/combat.js';
import { decodeBuild, decodeFight, encodeBuild, rulesStamp } from '../src/engine/replay.js';
import { toBuild } from '../src/engine/run.js';
import { WARRIORS } from '../src/data/warriors.js';
import * as Stand from '../src/engine/laststand.js';
import { createApp } from '../server/app.js';
import { openStore } from '../server/store.js';

let server;
let base;
const clock = Date.parse('2026-12-05T12:00:00Z');

before(async () => {
  const store = openStore(':memory:');
  server = createServer(createApp(store, { now: () => clock, random: () => 0 }));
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

/** Tokens by name, for finding a ghost's owner. */
const tokens = {};
const register = async (name) => (tokens[name] = (await call('POST', '/v1/players', { name })).token);

/** A bot plays a logged run, as the game does, from a seed the server issued. */
const botRun = (seed) => playRun(seed, 'smart', null, { log: true });

test('server: players register and rename, with names checked', async () => {
  assert.equal((await call('GET', '/v1/health')).stamp, rulesStamp());
  const p = await call('POST', '/v1/players', { name: '  Ragnar   Lothbrok ' });
  assert.equal(p.http, 200);
  assert.equal(p.name, 'Ragnar Lothbrok');
  assert.equal((await call('POST', '/v1/players', { name: 'x' })).http, 400);
  assert.equal((await call('POST', '/v1/players', { name: '<script>' })).http, 400);
  assert.equal((await call('PATCH', '/v1/players/me', { name: 'Bjorn' }, p.token)).name, 'Bjorn');
  assert.equal((await call('PATCH', '/v1/players/me', { name: 'Bjorn' }, 'wrong')).http, 401);
});

test('server: online runs are checked by replay, become ghosts, and can’t be rewritten', async () => {
  const a = await register('Alice');
  const b = await register('Bob');
  assert.equal((await call('POST', '/v1/runs', { stamp: 'old' }, a)).http, 409);
  // Alice plays a run on a server seed; each round checked is a ghost.
  const ra = await call('POST', '/v1/runs', { stamp: rulesStamp() }, a);
  assert.match(ra.seed, /^online:/);
  const run = botRun(ra.seed);
  const claim = { warriorId: run.warriorId, roster: null, log: run.log, ghosts: {} };
  const checked = await call('POST', `/v1/runs/${ra.id}/check`, claim, a);
  assert.equal(checked.http, 200, checked.error);
  assert.deepEqual([checked.wins, checked.losses, checked.status], [run.wins, run.losses, run.status]);
  assert.equal(checked.fights, run.history.length);
  // Sending it again is fine, and so is an older check arriving late.
  assert.equal((await call('POST', `/v1/runs/${ra.id}/check`, claim, a)).http, 200);
  const firstFight = run.log.findIndex((op) => op[0] === 'fight');
  const late = await call('POST', `/v1/runs/${ra.id}/check`, { ...claim, log: run.log.slice(0, firstFight + 1) }, a);
  assert.deepEqual([late.http, late.fights], [200, run.history.length]);

  // Bob's run meets Alice's round-2 build as a ghost.
  const rb = await call('POST', '/v1/runs', { stamp: rulesStamp() }, b);
  const g = await call('POST', `/v1/runs/${rb.id}/ghost`, { round: 2, seat: 'r1', warriorId: 'zulu', wins: 1 }, b);
  assert.ok(g.ghost, 'no ghost served');
  assert.equal(decodeBuild(g.ghost.code).entry.name, 'Alice');
  assert.equal(decodeBuild(g.ghost.code).entry.round, 2);
  // Asking again gives the same ghost; Alice is never her own ghost.
  assert.deepEqual((await call('POST', `/v1/runs/${rb.id}/ghost`, { round: 2, seat: 'r1', wins: 0 }, b)).ghost, g.ghost);
  const own = await call('POST', '/v1/runs', { stamp: rulesStamp() }, a);
  assert.equal((await call('POST', `/v1/runs/${own.id}/ghost`, { round: 2, wins: 1 }, a)).ghost, null);

  // Bob's claim must carry the ghost served for a round he fought.
  const bobRun = botRun(rb.seed);
  const noGhost = await call('POST', `/v1/runs/${rb.id}/check`, { warriorId: bobRun.warriorId, log: bobRun.log }, b);
  assert.equal(noGhost.http, 422);
  // ...and a run that failed a check stays out.
  assert.equal((await call('POST', `/v1/runs/${rb.id}/check`, { warriorId: bobRun.warriorId, log: bobRun.log }, b)).http, 422);

  // Rounds once checked are fixed: a log that plays them another way is refused.
  const re = await call('POST', '/v1/runs', { stamp: rulesStamp() }, a);
  const redo = botRun(re.seed);
  const second = redo.log.findIndex((op, i) => op[0] === 'fight' && redo.log.slice(0, i).some((o) => o[0] === 'fight'));
  const early = { warriorId: redo.warriorId, log: redo.log.slice(0, second + 1) };
  assert.equal((await call('POST', `/v1/runs/${re.id}/check`, early, a)).fights, 2);
  const other = playRun(`${re.seed}`, 'random', null, { log: true });
  assert.equal(other.warriorId, redo.warriorId);
  const rewrite = await call('POST', `/v1/runs/${re.id}/check`, { warriorId: other.warriorId, log: other.log }, a);
  assert.equal(rewrite.http, 422);
  assert.equal((await call('POST', `/v1/runs/${re.id}/check`, early, a)).http, 422);

  // A lie about a fight is caught by the replay.
  const rc = await call('POST', '/v1/runs', { stamp: rulesStamp() }, a);
  const liar = botRun(rc.seed);
  const log = structuredClone(liar.log);
  const at = log.findIndex((op) => op[0] === 'fight');
  log[at] = ['fight', log[at][1] === 'win' ? 'loss' : 'win'];
  const lie = await call('POST', `/v1/runs/${rc.id}/check`, { warriorId: liar.warriorId, log }, a);
  assert.equal(lie.http, 422);
  assert.match(lie.error, /doesn’t replay/);
  // Someone else's run, a made-up ghost.
  assert.equal((await call('POST', `/v1/runs/${ra.id}/check`, claim, b)).http, 404);
  const rd = await call('POST', '/v1/runs', { stamp: rulesStamp() }, b);
  const fake = await call('POST', `/v1/runs/${rd.id}/check`, { warriorId: 'viking', log: [], ghosts: { 2: { id: 'x', code: g.ghost.code } } }, b);
  assert.equal(fake.http, 422);
});

test('server: a ghost run checks when the claim carries the ghost it met', async () => {
  const a = await register('Cora');
  const b = await register('Dag');
  // Cora's checked run fills the pool for every round she fought.
  const ra = await call('POST', '/v1/runs', { stamp: rulesStamp() }, a);
  const ca = botRun(ra.seed);
  assert.equal((await call('POST', `/v1/runs/${ra.id}/check`, { warriorId: ca.warriorId, log: ca.log }, a)).http, 200);
  // Dag's run: fetch a ghost for round 2 and play it, as the game does.
  const rb = await call('POST', '/v1/runs', { stamp: rulesStamp() }, b);
  const { ghost } = await call('POST', `/v1/runs/${rb.id}/ghost`, { round: 2, seat: 'r2', wins: 0 }, b);
  assert.ok(ghost);
  const { createDraft, pick, pickable, startRun } = await import('../src/engine/lobby.js');
  const Run = await import('../src/engine/run.js');
  const { playRound } = await import('../src/engine/bot.js');
  const draft = createDraft(rb.seed, null);
  pick(draft, pickable(draft)[0]);
  const run = startRun(draft);
  run.log = [];
  run.ghosts = { 2: ghost };
  Run.buy(run, 0);
  playRound(run);
  Run.reroll(run);
  const met = playRound(run);
  assert.equal(met.opponent.personality, 'ghost');
  const res = await call('POST', `/v1/runs/${rb.id}/check`, { warriorId: run.warriorId, log: run.log, ghosts: run.ghosts }, b);
  assert.equal(res.http, 200, res.error);
  assert.equal(res.fights, 2);
  // The ghost's owner hears how it did, with the fight to watch; once,
  // however often Dag's run is checked.
  await call('POST', `/v1/runs/${rb.id}/check`, { warriorId: run.warriorId, log: run.log, ghosts: run.ghosts }, b);
  const owner = decodeBuild(ghost.code).entry.name;
  const news = await call('GET', '/v1/players/me/ghosts', undefined, tokens[owner]);
  assert.equal(news.fights.length, 1);
  const [gf] = news.fights;
  assert.deepEqual([gf.round, gf.opponent, gf.opponentWarriorId], [2, 'Dag', run.warriorId]);
  assert.equal(gf.outcome, { win: 'loss', loss: 'win', draw: 'draw' }[met.outcome]);
  const watched = decodeFight(gf.code);
  assert.ok(watched.ok && watched.sameRules);
  assert.equal(watched.fight.names.b.startsWith(`${owner}’s`), true);
  const replayed = simulateFight(watched.fight.a, watched.fight.b, watched.fight.seed, { arena: watched.fight.arena });
  assert.equal(replayed.winner === 'a' ? 'win' : replayed.winner === 'b' ? 'loss' : 'draw', met.outcome);
  assert.equal(news.record.wins + news.record.losses + news.record.draws, 1);
  assert.equal((await call('GET', `/v1/players/me/ghosts?since=${gf.id}`, undefined, tokens[owner])).fights.length, 0);
  assert.deepEqual((await call('GET', '/v1/players/me', undefined, b)).name, 'Dag');
  // Cora's finished run is on the week's board.
  const week = await call('GET', '/v1/runs/week', undefined, a);
  assert.ok(week.entries.some((e) => e.name === 'Cora' && e.you && e.wins === ca.wins));
});

test('server: the Last stand board ranks checked stands, one a player a day', async () => {
  const date = '2026-12-05';
  const players = [];
  for (const name of ['Stander', 'Holder']) players.push({ name, token: await register(name) });
  const logs = [];
  for (const [k, p] of players.entries()) {
    const st = Stand.createStand(date);
    if (k === 1) Stand.setTactic(st, 'tempo', 'relentless');
    while (st.status !== 'over') st.status === 'spoils' ? Stand.take(st, 0) : Stand.fight(st);
    logs.push(st);
    // Not over yet: refused.
    if (k === 0) assert.equal((await call('POST', `/v1/stand/${date}`, { stamp: rulesStamp(), log: st.log.slice(0, 1) }, p.token)).http, 422);
    const res = await call('POST', `/v1/stand/${date}`, { stamp: rulesStamp(), log: st.log }, p.token);
    assert.equal(res.http, 200, res.error);
    assert.equal(res.entry.beaten, st.beaten);
    assert.equal(res.entry.warriorId, Stand.standWarrior(date));
    if (k === 0) assert.equal((await call('POST', `/v1/stand/${date}`, { stamp: rulesStamp(), log: st.log }, p.token)).http, 409);
  }
  // A forged log doesn't replay.
  const cheat = { token: await register('Cheat') };
  assert.equal((await call('POST', `/v1/stand/${date}`, { stamp: rulesStamp(), log: [['take', 0]] }, cheat.token)).http, 422);
  assert.equal((await call('POST', `/v1/stand/${date}`, { stamp: 'old', log: logs[0].log }, cheat.token)).http, 409);
  const board = await call('GET', `/v1/stand/${date}`, undefined, players[1].token);
  assert.equal(board.players, 2);
  assert.ok(board.entries[0].beaten >= board.entries[1].beaten);
  assert.equal(board.you.name, 'Holder');
  assert.equal((await call('GET', '/v1/stand/soon')).http, 400);
});

test('server: the daily leaderboard ranks checked results, one per player', async () => {
  const date = '2026-12-05';
  const players = [];
  for (const name of ['Erik', 'Freya', 'Gunnar']) players.push({ name, token: await register(name) });
  const results = [];
  for (const [i, p] of players.entries()) {
    // The bot plays the day's draft the same way for each of them.
    const run = playRun(`daily:${date}`, 'smart', null, { log: true });
    const res = await call('POST', `/v1/daily/${date}`, { stamp: rulesStamp(), warriorId: run.warriorId, log: run.log }, p.token);
    assert.equal(res.http, 200, res.error);
    results.push(res);
    if (i === 0) assert.equal((await call('POST', `/v1/daily/${date}`, { stamp: rulesStamp(), warriorId: run.warriorId, log: run.log }, p.token)).http, 409);
  }
  const board = await call('GET', `/v1/daily/${date}`, undefined, players[1].token);
  assert.equal(board.entries.length, 3);
  assert.deepEqual(board.entries.map((e) => e.rank), [1, 2, 3]);
  assert.equal(board.you.name, 'Freya');
  assert.equal((await call('GET', `/v1/daily/${date}`)).you, null);
  // An unfinished run, a closed day, a run that doesn't replay.
  const half = playRun(`daily:${date}`, 'smart', null, { log: true });
  const cut = half.log.slice(0, half.log.findIndex((op) => op[0] === 'fight') + 1);
  const late = await register('Late');
  assert.equal((await call('POST', `/v1/daily/${date}`, { stamp: rulesStamp(), warriorId: half.warriorId, log: cut }, late)).http, 422);
  assert.equal((await call('POST', '/v1/daily/2026-11-01', { stamp: rulesStamp(), warriorId: half.warriorId, log: half.log }, late)).http, 400);
  assert.equal((await call('POST', `/v1/daily/${date}`, { stamp: rulesStamp(), warriorId: half.warriorId, log: [['fight', 'win']] }, late)).http, 422);
});

test('server: bad requests get clear errors', async () => {
  assert.equal((await call('GET', '/nope')).http, 404);
  const res = await fetch(`${base}/v1/players`, { method: 'POST', body: '{bad' });
  assert.equal(res.status, 400);
  const big = await fetch(`${base}/v1/players`, { method: 'POST', body: 'x'.repeat(600 * 1024) }).catch(() => ({ status: 413 }));
  assert.equal(big.status, 413);
  const opts = await fetch(`${base}/v1/players`, { method: 'OPTIONS' });
  assert.equal(opts.headers.get('access-control-allow-origin'), '*');
});

test('server: a player’s save is kept for their other devices, and only theirs', async () => {
  const t = await register('Saver');
  const other = await register('Other');
  let r = await call('GET', '/v1/players/me/save', undefined, t);
  assert.equal(r.http, 200);
  assert.equal(r.save, null);
  r = await call('POST', '/v1/players/me/save', { save: 'FODS1-abc' }, t);
  assert.equal(r.ok, true);
  r = await call('GET', '/v1/players/me/save', undefined, t);
  assert.equal(r.save, 'FODS1-abc');
  r = await call('GET', '/v1/players/me/save', undefined, other);
  assert.equal(r.save, null);
  r = await call('POST', '/v1/players/me/save', { save: 'x'.repeat(70000) }, t);
  assert.equal(r.http, 400);
  r = await call('GET', '/v1/players/me/save');
  assert.equal(r.http, 401);
});

test('server: a run with a mutator is checked under it and meets only ghosts from runs with the same one', async () => {
  const a = await register('Hilda');
  const b = await register('Ivar');
  const rb = await call('POST', '/v1/runs', { stamp: rulesStamp() }, b);
  // No plunder runs yet: no ghost, though normal runs fill the pool.
  assert.equal((await call('POST', `/v1/runs/${rb.id}/ghost`, { round: 2, wins: 0, mutator: 'plunder' }, b)).ghost, null);
  const ra = await call('POST', '/v1/runs', { stamp: rulesStamp() }, a);
  const run = playRun(ra.seed, 'smart', null, { log: true, mutator: 'plunder' });
  // Checked without its mutator, the log is another run, and fails.
  const rc = await call('POST', '/v1/runs', { stamp: rulesStamp() }, a);
  const other = playRun(rc.seed, 'smart', null, { log: true, mutator: 'plunder' });
  assert.equal((await call('POST', `/v1/runs/${rc.id}/check`, { warriorId: other.warriorId, log: other.log }, a)).http, 422);
  const res = await call('POST', `/v1/runs/${ra.id}/check`, { warriorId: run.warriorId, log: run.log, mutator: 'plunder' }, a);
  assert.equal(res.http, 200, res.error);
  assert.equal(res.wins, run.wins);
  const { ghost } = await call('POST', `/v1/runs/${rb.id}/ghost`, { round: 2, wins: 0, mutator: 'plunder' }, b);
  assert.equal(decodeBuild(ghost.code).entry.name, 'Hilda');
  // And Hilda's plunder builds don't turn up in normal runs.
  const rn = await call('POST', '/v1/runs', { stamp: rulesStamp() }, b);
  for (const round of [1, 2, 3]) {
    const g = (await call('POST', `/v1/runs/${rn.id}/ghost`, { round, wins: 0 }, b)).ghost;
    assert.ok(!g || decodeBuild(g.code).entry.name !== 'Hilda');
  }
});

test('server: now and then, your own best crowned run comes back as your ghost, as it was that round', async () => {
  // A server of its own, whose dice always roll low: the chance always hits.
  const store = openStore(':memory:');
  const app = createServer(createApp(store, { now: () => clock, random: () => 0 }));
  await new Promise((ok) => app.listen(0, '127.0.0.1', ok));
  const at = `http://127.0.0.1:${app.address().port}`;
  const send = async (method, path, body, token) => {
    const res = await fetch(at + path, { method, headers: { 'content-type': 'application/json', authorization: `Bearer ${token}` }, body: body && JSON.stringify(body) });
    return { ...(await res.json()), http: res.status };
  };
  try {
    const me = (await (await fetch(at + '/v1/players', { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ name: 'Edda' }) })).json()).token;
    // Edda's first run, checked, then (as if) crowned.
    const first = await send('POST', '/v1/runs', { stamp: rulesStamp() }, me);
    const played = botRun(first.seed);
    assert.equal((await send('POST', `/v1/runs/${first.id}/check`, { warriorId: played.warriorId, log: played.log }, me)).http, 200);
    const old = store.run(first.id);
    store.updateRun(first.id, { updated: clock, warriorId: old.warrior_id, fights: old.fights, wins: old.wins, losses: old.losses, status: 'won', crowned: true });
    assert.ok(store.snapshot(`${first.id}:5`), 'the crowned run never reached round 5');

    const next = await send('POST', '/v1/runs', { stamp: rulesStamp() }, me);
    // Not before round 4, nor in a champion's round (4); then once, named for the warrior and the day.
    assert.equal((await send('POST', `/v1/runs/${next.id}/ghost`, { round: 3, wins: 1 }, me)).ghost, null);
    assert.equal((await send('POST', `/v1/runs/${next.id}/ghost`, { round: 4, wins: 1 }, me)).ghost, null);
    const { ghost } = await send('POST', `/v1/runs/${next.id}/ghost`, { round: 5, wins: 1 }, me);
    assert.ok(ghost?.self, 'no ghost of your own');
    assert.equal(ghost.name, `Your ${WARRIORS[old.warrior_id].name} of 5 December`);
    assert.equal(ghost.code, store.snapshot(`${first.id}:5`).code);
    assert.deepEqual((await send('POST', `/v1/runs/${next.id}/ghost`, { round: 5, wins: 0 }, me)).ghost, ghost);
    assert.equal((await send('POST', `/v1/runs/${next.id}/ghost`, { round: 6, wins: 1 }, me)).ghost, null);
    // Not with a mutator.
    const mut = await send('POST', '/v1/runs', { stamp: rulesStamp() }, me);
    assert.equal((await send('POST', `/v1/runs/${mut.id}/ghost`, { round: 5, wins: 1, mutator: 'blood-moon' }, me)).ghost?.self, undefined);

    // Fought, the claim checks, and you hear no news from yourself.
    const { createDraft, pick, pickable, startRun } = await import('../src/engine/lobby.js');
    const { playRound } = await import('../src/engine/bot.js');
    const draft = createDraft(next.seed, null);
    pick(draft, pickable(draft)[0]);
    const run = startRun(draft);
    run.log = [];
    run.ghosts = { 5: ghost };
    let met = null;
    for (let i = 0; i < 5 && run.status === 'shopping'; i++) met = playRound(run);
    assert.equal(run.history.length, 5);
    assert.equal(met.opponent.personality, 'ghost');
    const res = await send('POST', `/v1/runs/${next.id}/check`, { warriorId: run.warriorId, log: run.log, ghosts: run.ghosts }, me);
    assert.equal(res.http, 200, res.error);
    assert.equal((await send('GET', '/v1/players/me/ghosts', undefined, me)).fights.length, 0);
  } finally {
    app.close();
  }
});

test('server: a friend challenge is answered once a friend, judged by the server, and in its sender’s news', async () => {
  const a = await register('Leif');
  const b = await register('Astrid');
  const c = await register('Sigrid');
  const runA = botRun('challenge:a');
  const runB = botRun('challenge:b');
  const buildCode = (r, name) => encodeBuild({ build: toBuild(r), name, round: r.round });
  const mine = buildCode(runA, 'Anything');
  // Sending one needs a player and a build from this version.
  assert.equal((await call('POST', '/v1/challenges', { build: mine })).http, 401);
  assert.equal((await call('POST', '/v1/challenges', { build: 'nope' }, a)).http, 400);
  const sent = await call('POST', '/v1/challenges', { build: mine }, a);
  assert.equal(sent.http, 200);
  assert.match(sent.id, /^[2-9A-HJKMNP-Z]{6}$/);
  // A friend sees whose it is, the warrior and the gear, not the code.
  const seen = await call('GET', `/v1/challenges/${sent.id.toLowerCase()}`, undefined, b);
  assert.equal(seen.from, 'Leif');
  assert.equal(seen.warriorId, runA.warriorId);
  assert.ok(seen.gear.length > 0 && !('code' in seen) && seen.answered === null && !seen.yours);
  assert.equal((await call('GET', '/v1/challenges/ZZZZZZ')).http, 404);
  // Not your own.
  assert.equal((await call('POST', `/v1/challenges/${sent.id}/answer`, { build: mine }, a)).http, 400);
  // The answer: the server's fight, from the friend's side, the same played here.
  const ans = await call('POST', `/v1/challenges/${sent.id}/answer`, { build: buildCode(runB, null) }, b);
  assert.equal(ans.http, 200);
  assert.ok(ans.counted);
  const fight = decodeFight(ans.code);
  assert.ok(fight.ok && fight.sameRules);
  assert.equal(fight.fight.names.a, `Astrid’s ${WARRIORS[runB.warriorId].name}`);
  assert.equal(fight.fight.names.b, `Leif’s ${WARRIORS[runA.warriorId].name}`);
  const played = simulateFight(fight.fight.a, fight.fight.b, fight.fight.seed, { arena: fight.fight.arena });
  assert.equal(ans.outcome, played.winner === 'a' ? 'win' : played.winner === 'b' ? 'loss' : 'draw');
  // Only the first answer counts.
  const again = await call('POST', `/v1/challenges/${sent.id}/answer`, { build: buildCode(botRun('challenge:c'), null) }, b);
  assert.equal(again.counted, false);
  assert.equal(again.code, ans.code);
  assert.equal((await call('GET', `/v1/challenges/${sent.id}`, undefined, b)).answered.code, ans.code);
  await call('POST', `/v1/challenges/${sent.id}/answer`, { build: buildCode(botRun('challenge:c'), null) }, c);
  // The sender's news: both answers, from the challenge's side.
  const news = await call('GET', '/v1/players/me/challenges', undefined, a);
  assert.equal(news.challenges.length, 1);
  assert.equal(news.challenges[0].answers, 2);
  assert.deepEqual(news.answers.map((x) => x.opponent), ['Sigrid', 'Astrid']);
  assert.equal(news.answers[1].outcome, { win: 'loss', loss: 'win' }[ans.outcome] ?? 'draw');
  assert.equal((await call('GET', '/v1/players/me/challenges', undefined, b)).challenges.length, 0);
});

test('server: a challenge may name a duel custom, and the answer is fought by it', async () => {
  const a = await register('Gunnar');
  const b = await register('Kjartan');
  const buildCode = (r) => encodeBuild({ build: toBuild(r), name: null, round: r.round });
  const runA = botRun('custom-challenge:a');
  const runB = botRun('custom-challenge:b');
  assert.equal((await call('POST', '/v1/challenges', { build: buildCode(runA), custom: 'duel' }, a)).http, 400);
  assert.equal((await call('POST', '/v1/challenges', { build: buildCode(runA), custom: 7 }, a)).http, 400);
  const sent = await call('POST', '/v1/challenges', { build: buildCode(runA), custom: 'holmgang' }, a);
  assert.equal(sent.http, 200);
  assert.equal(sent.custom, 'holmgang');
  // The friend sees it before answering; the sender, in their news.
  assert.equal((await call('GET', `/v1/challenges/${sent.id}`, undefined, b)).custom, 'holmgang');
  assert.equal((await call('GET', '/v1/players/me/challenges', undefined, a)).challenges[0].custom, 'holmgang');
  // The fight is the custom's, and its code carries it.
  const ans = await call('POST', `/v1/challenges/${sent.id}/answer`, { build: buildCode(runB) }, b);
  assert.equal(ans.http, 200);
  const { fight } = decodeFight(ans.code);
  assert.equal(fight.custom, 'holmgang');
  const played = simulateFight(fight.a, fight.b, fight.seed, { arena: fight.arena, custom: 'holmgang' });
  assert.equal(ans.outcome, played.winner === 'a' ? 'win' : played.winner === 'b' ? 'loss' : 'draw');
  // Without one, none: the challenges sent before customs could be named.
  const plain = await call('POST', '/v1/challenges', { build: buildCode(runA) }, a);
  assert.equal(plain.custom, null);
  assert.equal((await call('GET', `/v1/challenges/${plain.id}`, undefined, b)).custom, null);
  const ans2 = await call('POST', `/v1/challenges/${plain.id}/answer`, { build: buildCode(runB) }, b);
  assert.equal(decodeFight(ans2.code).fight.custom, undefined);
});

test('store: a database from before challenges had customs gets the column, its challenges none', () => {
  const path = join(tmpdir(), `fod-store-${process.pid}-${Date.now()}.db`);
  try {
    const old = new DatabaseSync(path);
    old.exec(`CREATE TABLE challenges (id TEXT PRIMARY KEY, owner_id TEXT NOT NULL, warrior_id TEXT NOT NULL,
      round INTEGER, code TEXT NOT NULL, created INTEGER NOT NULL)`);
    old.exec("INSERT INTO challenges VALUES ('OLD234', 'p', 'viking', 3, 'FOD-x', 1)");
    old.close();
    const store = openStore(path);
    store.addChallenge({ id: 'NEW234', ownerId: 'p', warriorId: 'zulu', round: 2, code: 'FOD-y', custom: 'munus', created: 2 });
    const rows = store.challengesOf('p', 10);
    assert.deepEqual(rows.map((r) => [r.id, r.custom]), [['NEW234', 'munus'], ['OLD234', null]]);
    store.close();
  } finally {
    for (const f of [path, `${path}-wal`, `${path}-shm`]) rmSync(f, { force: true });
  }
});
