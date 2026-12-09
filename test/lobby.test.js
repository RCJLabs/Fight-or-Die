import assert from 'node:assert/strict';
import { createServer } from 'node:http';
import { after, before, test } from 'node:test';
import { playRound } from '../src/engine/bot.js';
import { rivalFor } from '../src/engine/lobby.js';
import { simulateFight } from '../src/engine/combat.js';
import { decodeFight, rulesStamp } from '../src/engine/replay.js';
import * as Run from '../src/engine/run.js';
import { DUO_RULES } from '../src/data/duo.js';
import { ITEMS } from '../src/data/items/index.js';
import { createApp } from '../server/app.js';
import { LOBBY_RULES, SEATS, lobbyFor, pairings } from '../server/lobbies.js';
import { openStore } from '../server/store.js';

let server;
let base;
let clock = Date.parse('2026-12-05T12:00:00Z');
let rolls = 0;

before(async () => {
  const store = openStore(':memory:');
  server = createServer(createApp(store, { now: () => clock, random: () => ((rolls++ * 0.618034) % 1) }));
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
const register = async (name) => (await call('POST', '/v1/players', { name })).token;
const stamp = rulesStamp();

test('lobbies: the round robin pairs every seat with every other, and both agree', () => {
  const order = ['s4', 's2', 's6', 's1', 's5', 's3'];
  const met = Object.fromEntries(order.map((s) => [s, new Set()]));
  for (let k = 0; k < 5; k++) {
    const p = pairings(order, k);
    for (const s of order) {
      assert.notEqual(p[s], s);
      assert.equal(p[p[s]], s);
      met[s].add(p[s]);
    }
  }
  for (const s of order) assert.equal(met[s].size, 5);
  // Each run's rivals, in order, are the seats the server pairs it with.
  const lobby = { order, picks: Object.fromEntries(order.map((s, i) => [s, ['viking', 'samurai', 'knight', 'zulu', 'mongol', 'aztec'][i]])), seats: { s1: { name: 'Ada' } } };
  for (const seat of SEATS) {
    const mine = lobbyFor(lobby, seat);
    assert.equal(mine.order.filter((x) => x === 'you').length, 1);
    for (let k = 0; k < 5; k++) {
      const rival = mine.rivals[k];
      assert.equal(rival.warriorId, lobby.picks[pairings(order, k)[seat]]);
    }
  }
});

/** A player at the table: their token, and their run once the draft is done. */
async function seat(name) {
  return { name, token: await register(name), run: null };
}

/** Plays a lobby's draft: each player picks the first warrior free when it's their turn. */
async function draft(code, players) {
  for (let guard = 0; guard < 20; guard++) {
    let view;
    for (const p of players) {
      view = await call('GET', `/v1/lobbies/${code}`, undefined, p.token);
      if (view.status !== 'draft') continue;
      if (view.draft.order[view.draft.turn] === view.you) {
        const taken = new Set(Object.values(view.draft.picks));
        const r = await call('POST', `/v1/lobbies/${code}/pick`, { warriorId: view.draft.offered.find((w) => !taken.has(w)) }, p.token);
        assert.equal(r.http, 200, r.error);
      }
    }
    if (view.status === 'play') return view;
  }
  throw new Error('the draft never ended');
}

test('lobbies: players draft together, are paired each round, and see the same fight', async () => {
  const [ada, bo, cy] = await Promise.all(['Ada', 'Bo', 'Cy'].map(seat));
  const made = await call('POST', '/v1/lobbies', { stamp }, ada.token);
  assert.equal(made.http, 200, made.error);
  assert.equal(made.status, 'open');
  const code = made.code;
  assert.match(code, /^[A-Z0-9]{5}$/);
  for (const p of [bo, cy]) assert.equal((await call('POST', `/v1/lobbies/${code}/join`, { stamp }, p.token)).players > 1, true);
  assert.equal((await call('POST', `/v1/lobbies/${code}/start`, {}, bo.token)).http, 403);
  assert.equal((await call('POST', `/v1/lobbies/${code}/join`, { stamp: 'old' }, (await seat('Late')).token)).http, 409);
  assert.equal((await call('POST', `/v1/lobbies/${code}/start`, {}, ada.token)).status, 'draft');
  const players = [ada, bo, cy];
  await draft(code, players);
  for (const p of players) {
    const v = await call('GET', `/v1/lobbies/${code}`, undefined, p.token);
    p.view = v;
    p.run = Run.createRun(v.run.warriorId, v.run.seed, v.run.lobby);
    p.run.log = [];
    p.run.ghosts = {};
    p.runId = v.run.id;
  }
  // Everyone shares one seed, and holds a different warrior.
  assert.equal(new Set(players.map((p) => p.run.seed)).size, 1);
  assert.equal(new Set(players.map((p) => p.run.warriorId)).size, 3);

  let met = 0;
  const nextByRound = {};
  for (let round = 1; round <= 5; round++) {
    // A fight before the lobby pairs the round is refused.
    if (round === 1) {
      const early = structuredClone(ada.run);
      playRound(early);
      const r = await call('POST', `/v1/runs/${ada.runId}/check`, { log: early.log, ghosts: {} }, ada.token);
      assert.equal(r.http, 400);
    }
    // The round's fights between the others, known before it's paired.
    const ahead = (await call('GET', `/v1/lobbies/${code}`, undefined, ada.token)).next;
    for (const f of ahead) assert.ok(f.a !== 'you' && f.b !== 'you' && f.names.a && f.names.b);
    nextByRound[round] = ahead;
    for (const p of players) {
      if (p.run.status !== 'shopping') continue;
      for (let i = 0; i < Run.RULES.shopSize; i++) Run.buy(p.run, i);
      const r = await call('POST', `/v1/lobbies/${code}/ready`, { round, log: p.run.log, ghosts: p.run.ghosts }, p.token);
      assert.equal(r.http, 200, r.error);
    }
    const outcomes = {};
    for (const p of players) {
      if (p.run.status !== 'shopping') continue;
      const v = await call('GET', `/v1/lobbies/${code}`, undefined, p.token);
      assert.equal(v.resolved, round);
      if (v.ghosts[round]) p.run.ghosts[round] = v.ghosts[round];
      const { outcome, opponent } = playRound(p.run);
      outcomes[p.name] = { outcome, against: opponent.ghost?.name ?? null, seat: rivalFor(p.run.lobby, round) };
      const c = await call('POST', `/v1/runs/${p.runId}/check`, { log: p.run.log, ghosts: p.run.ghosts }, p.token);
      assert.equal(c.http, 200, c.error);
      assert.equal(c.fights, round);
    }
    // Players paired with each other saw one fight from either side.
    for (const [name, o] of Object.entries(outcomes)) {
      if (!o.against) continue;
      met++;
      const theirs = outcomes[o.against];
      assert.equal(theirs.against, name);
      assert.equal(theirs.outcome, { win: 'loss', loss: 'win', draw: 'draw' }[o.outcome]);
    }
  }
  assert.ok(met >= 2, `players met each other ${met} times`);
  const end = await call('GET', `/v1/lobbies/${code}`, undefined, ada.token);
  assert.equal(end.seats.filter((s) => s.name).length, 3);
  // Each fight called ahead was the fight played, the same two seats.
  const pair = (f) => [f.a, f.b].sort().join('|');
  let ahead = 0;
  for (const [round, fs] of Object.entries(nextByRound)) {
    const played = new Set(end.fights.filter((f) => f.round === Number(round)).map(pair));
    for (const f of fs) {
      assert.ok(played.has(pair(f)), `round ${round}: ${pair(f)} was called ahead but not played`);
      ahead++;
    }
  }
  assert.ok(ahead > 0, 'some fights were known ahead');
  assert.ok(end.seats.some((s) => s.wins > 0));

  // The lobby's fights, for a player whose run is over to watch: each
  // player's fight once a round (two who met share one), each code playing
  // out as it went, the result from side a.
  assert.ok(end.fights.length > 0 && end.fights.every((f) => !f.code));
  for (let round = 1; round <= 5; round++) {
    const rf = await call('GET', `/v1/lobbies/${code}/fights/${round}`, undefined, ada.token);
    assert.equal(rf.http, 200, rf.error);
    assert.deepEqual(rf.fights.map((f) => [f.a, f.b]), end.fights.filter((f) => f.round === round).map((f) => [f.a, f.b]));
    for (const p of players) {
      if (p.run.history.length < round) continue;
      const mine = rf.fights.filter((f) => f.names.a.startsWith(`${p.name}’s`) || f.names.b.startsWith(`${p.name}’s`));
      assert.equal(mine.length, 1, `${p.name} in round ${round}`);
    }
    for (const f of rf.fights) {
      const d = decodeFight(f.code);
      assert.ok(d.ok, d.error);
      const res = simulateFight(d.fight.a, d.fight.b, d.fight.seed, { arena: d.fight.arena });
      assert.equal(res.winner === 'a' ? 'win' : res.winner === 'b' ? 'loss' : 'draw', f.outcome);
      assert.ok(f.a === 'you' || /^r[1-5]$/.test(f.a));
    }
  }
  assert.equal((await call('GET', `/v1/lobbies/${code}/fights/0`, undefined, ada.token)).http, 400);
});

test('lobbies: a quick match fills, starts on its own, and drops a player who runs out of time', async () => {
  const [dee, eve] = await Promise.all(['Dee', 'Eve'].map(seat));
  const a = await call('POST', '/v1/lobbies', { stamp, quick: true }, dee.token);
  const b = await call('POST', '/v1/lobbies', { stamp, quick: true }, eve.token);
  assert.equal(a.code, b.code);
  assert.ok(b.startsIn > 0);
  clock += LOBBY_RULES.quickStartMs + 1;
  // Nobody picks: the draft's clock runs out on each of them.
  for (let i = 0; i < 6; i++) {
    clock += LOBBY_RULES.pickMs + 1;
    await call('GET', `/v1/lobbies/${a.code}`, undefined, dee.token);
  }
  const v = await call('GET', `/v1/lobbies/${a.code}`, undefined, dee.token);
  assert.equal(v.status, 'play');
  assert.equal(Object.keys(v.draft.picks).length, 6);
  // Dee is ready; Eve isn't, and drops out when the round's time is up.
  const run = Run.createRun(v.run.warriorId, v.run.seed, v.run.lobby);
  run.log = [];
  assert.equal((await call('POST', `/v1/lobbies/${a.code}/ready`, { round: 1, log: run.log, ghosts: {} }, dee.token)).http, 200);
  clock += LOBBY_RULES.firstRoundMs + 1;
  const after1 = await call('GET', `/v1/lobbies/${a.code}`, undefined, dee.token);
  assert.equal(after1.resolved, 1);
  assert.equal(after1.seats.find((s) => s.name === 'Eve').state, 'dropped');
  assert.deepEqual(after1.ghosts, {});
  // Eve's run plays on as an ordinary online run.
  const ev = await call('GET', `/v1/lobbies/${a.code}`, undefined, eve.token);
  assert.equal((await call('POST', `/v1/runs/${ev.run.id}/ghost`, { round: 1, wins: 0 }, eve.token)).http, 200);
  // Leaving hands the seat to a bot; the last player out ends the lobby.
  assert.equal((await call('POST', `/v1/lobbies/${a.code}/leave`, {}, dee.token)).left, true);
  assert.equal((await call('GET', `/v1/lobbies/${a.code}`, undefined, eve.token)).status, 'done');
});

test('lobbies: a lie in the ready claim spoils the run, and strangers can’t look', async () => {
  const [fay, gus] = await Promise.all(['Fay', 'Gus'].map(seat));
  const l = await call('POST', '/v1/lobbies', { stamp }, fay.token);
  assert.equal((await call('GET', `/v1/lobbies/${l.code}`, undefined, gus.token)).http, 404);
  await call('POST', `/v1/lobbies/${l.code}/start`, {}, fay.token);
  const v = await draft(l.code, [fay]);
  const bad = await call('POST', `/v1/lobbies/${l.code}/ready`, { round: 1, log: [['buy', 99]], ghosts: {} }, fay.token);
  assert.equal(bad.http, 422);
  assert.equal(v.seats.filter((s) => s.state === 'bot').length, 5);
});

test('lobbies: a Duo lobby seats pairs, friends sit together, and every run agrees each round', async () => {
  const Duo = await import('../src/engine/duo.js');
  const [ada, bo, cy, di] = await Promise.all(['Ada2', 'Bo2', 'Cy2', 'Di2'].map(seat));
  const made = await call('POST', '/v1/lobbies', { stamp, duo: true }, ada.token);
  assert.equal(made.http, 200, made.error);
  assert.equal(made.duo, true);
  assert.equal(made.seats.length, 8);
  const code = made.code;
  for (const p of [bo, cy, di]) assert.equal((await call('POST', `/v1/lobbies/${code}/join`, { stamp }, p.token)).http, 200);
  // Players spread over the pairs as they join; Bo sits with Ada.
  let v = await call('GET', `/v1/lobbies/${code}`, undefined, bo.token);
  assert.deepEqual(v.seats.filter((s) => s.name).map((s) => s.seat), ['s1', 's3', 's5', 's7']);
  assert.equal((await call('POST', `/v1/lobbies/${code}/sit`, { seat: 's1' }, bo.token)).http, 409);
  v = await call('POST', `/v1/lobbies/${code}/sit`, { seat: 's2' }, bo.token);
  assert.equal(v.http, 200, v.error);
  assert.equal(v.you, 's2');
  assert.equal((await call('POST', `/v1/lobbies/${code}/start`, {}, ada.token)).status, 'draft');
  const players = [ada, bo, cy, di];
  await draft(code, players);
  for (const p of players) {
    const pv = await call('GET', `/v1/lobbies/${code}`, undefined, p.token);
    p.seat = pv.you;
    p.run = Duo.createLobbyRun(pv.run.warriorId, pv.run.seed, pv.run.duo);
    p.run.log = [];
    p.run.ghosts = {};
    p.runId = pv.run.id;
  }
  assert.equal(Duo.mateOf(ada.run.duo.lobby, 's1'), 's2');
  let chose = 0;
  let metPlayers = 0;
  let gotGold = 0;
  let gotGear = 0;
  for (let round = 1; round <= 5; round++) {
    // The home pair chooses the matchup; the other can't.
    for (const p of players) {
      if (p.run.status !== 'shopping') continue;
      const pv = await call('GET', `/v1/lobbies/${code}`, undefined, p.token);
      if (!pv.meeting) continue;
      const r = await call('POST', `/v1/lobbies/${code}/face`, { round, face: 1 }, p.token);
      assert.equal(r.http, pv.meeting.home ? 200 : 409, r.error);
      if (pv.meeting.home) {
        assert.equal(r.meeting.face, 1);
        chose++;
      }
    }
    for (const p of players) {
      if (p.run.status !== 'shopping') continue;
      // A partner's gear arrives as a free pick: taken, stars kept.
      // (other picks ahead of it, spoils or a champion's relic, let go)
      while (p.run.discoveries.some((x) => x.reason === 'gift') && p.run.discoveries[0].reason !== 'gift') Run.skipDiscovery(p.run);
      if (p.run.discoveries[0]?.reason === 'gift') {
        const d = p.run.discoveries[0];
        assert.equal(Run.pickDiscovery(p.run, 0).ok, true);
        assert.equal(p.run.loadout[ITEMS[d.options[0]].slot].id, d.options[0]);
        gotGear++;
      }
      // Gifts: Ada sends Bo gold, then gear, by turns, before she shops; Cy's partner is a bot.
      if (p === ada) {
        const slot = ['main', 'dagger', 'ranged', 'shield'].find((x) => p.run.loadout[x]);
        const res = round % 2 ? Run.giftGold(p.run, Math.min(3, p.run.gold)) : Run.giftSlot(p.run, slot);
        if (p.run.gold > 0 || round % 2 === 0) assert.equal(res.ok, true, res.error);
        assert.equal(Run.giftGold(p.run, 1).ok, false, 'one gift a round');
      }
      for (let i = 0; i < Run.RULES.shopSize; i++) Run.buy(p.run, i);
      if (p === cy) assert.match(Run.giftRefusal(p.run), /bot/);
      const r = await call('POST', `/v1/lobbies/${code}/ready`, { round, log: p.run.log, ghosts: p.run.ghosts }, p.token);
      assert.equal(r.http, 200, r.error);
    }
    const out = {};
    for (const p of players) {
      if (p.run.status !== 'shopping') continue;
      const pv = await call('GET', `/v1/lobbies/${code}`, undefined, p.token);
      assert.equal(pv.resolved, round);
      p.run.ghosts = pv.ghosts;
      // Bo is served Ada's gift with the round, as her checked run sent it.
      if (p === bo) assert.deepEqual(pv.ghosts[round].gift ?? null, ada.run.gifts?.[round] ?? null);
      // The same round without the gift: Bo ends it that much poorer.
      const bare = structuredClone(p.run);
      if (bare.ghosts[round]) delete bare.ghosts[round].gift;
      Duo.playLobbyRound(bare);
      const played = Duo.playLobbyRound(p.run);
      if (p === bo && pv.ghosts[round].gift?.gold && p.run.status === 'shopping') {
        assert.equal(p.run.gold - bare.gold, pv.ghosts[round].gift.gold);
        gotGold++;
      }
      out[p.seat] = played;
      if (played.fights[0].opponent.ghost) metPlayers++;
      const c = await call('POST', `/v1/runs/${p.runId}/check`, { log: p.run.log, ghosts: p.run.ghosts }, p.token);
      assert.equal(c.http, 200, c.error);
      assert.equal(c.fights, round);
    }
    // Partners record one result; a pair met by another records the opposite.
    for (const [s, o] of Object.entries(out)) {
      const mate = Duo.mateOf(ada.run.duo.lobby, s);
      if (out[mate]) assert.equal(out[mate].team.outcome, o.team.outcome);
      const foe = o.fights[0].opponent.seat;
      if (foe && out[foe]) assert.equal(out[foe].team.outcome, { win: 'loss', loss: 'win', draw: 'draw' }[o.team.outcome]);
    }
  }
  assert.ok(chose > 0, 'a home pair chose a matchup');
  assert.ok(gotGold > 0 && gotGear > 0, `gifts arrived: ${gotGold} of gold, ${gotGear} of gear`);
  assert.ok(metPlayers > 0, 'players met each other');
  const end = await call('GET', `/v1/lobbies/${code}/fights/1`, undefined, ada.token);
  assert.equal(end.http, 200, end.error);
  for (const f of end.fights) assert.ok(decodeFight(f.code).ok);
});

test('lobbies: Duo partners send quick pings, kept on the pair, one at a time', async () => {
  const [ada, bo, cy] = await Promise.all(['Ada3', 'Bo3', 'Cy3'].map(seat));
  const made = await call('POST', '/v1/lobbies', { stamp, duo: true }, ada.token);
  const code = made.code;
  for (const p of [bo, cy]) assert.equal((await call('POST', `/v1/lobbies/${code}/join`, { stamp }, p.token)).http, 200);
  assert.equal((await call('POST', `/v1/lobbies/${code}/sit`, { seat: 's2' }, bo.token)).http, 200);
  assert.equal((await call('POST', `/v1/lobbies/${code}/ping`, { ping: 'nonsense' }, ada.token)).http, 400);
  let v = await call('POST', `/v1/lobbies/${code}/ping`, { ping: 'heavy' }, ada.token);
  assert.equal(v.http, 200, v.error);
  assert.deepEqual(v.pings.map((p) => [p.seat, p.ping, p.you]), [['s1', 'heavy', true]]);
  // One at a time: again at once is refused; later it's fine.
  assert.equal((await call('POST', `/v1/lobbies/${code}/ping`, { ping: 'light' }, ada.token)).http, 429);
  clock += 2000;
  // Bo, her partner, sees hers and answers; Cy, in another pair, sees none.
  v = await call('POST', `/v1/lobbies/${code}/ping`, { ping: 'bow' }, bo.token);
  assert.deepEqual(v.pings.map((p) => [p.seat, p.ping, p.you, p.name]), [['s1', 'heavy', false, 'Ada3'], ['s2', 'bow', true, 'Bo3']]);
  assert.deepEqual((await call('GET', `/v1/lobbies/${code}`, undefined, cy.token)).pings, []);
  // The pair keeps the last few.
  for (let i = 0; i < 8; i++) {
    clock += 2000;
    await call('POST', `/v1/lobbies/${code}/ping`, { ping: 'ready' }, ada.token);
  }
  assert.equal((await call('GET', `/v1/lobbies/${code}`, undefined, bo.token)).pings.length, DUO_RULES.pings.kept);
  // Not in an ordinary lobby.
  const solo = await call('POST', '/v1/lobbies', { stamp }, cy.token);
  assert.equal((await call('POST', `/v1/lobbies/${solo.code}/ping`, { ping: 'heavy' }, cy.token)).http, 409);
});

test('lobbies: a relay Duo lobby plays each meeting as one relay, the same in all four runs, each pair choosing its lead', async () => {
  const Duo = await import('../src/engine/duo.js');
  // A minute on: the requests per minute are counted on the test's clock.
  clock += 60000;
  const [ada, bo, cy, di] = await Promise.all(['Ada3', 'Bo3', 'Cy3', 'Di3'].map(seat));
  const made = await call('POST', '/v1/lobbies', { stamp, duo: true, relay: true }, ada.token);
  assert.equal(made.http, 200, made.error);
  assert.equal(made.relay, true);
  const code = made.code;
  for (const p of [bo, cy, di]) assert.equal((await call('POST', `/v1/lobbies/${code}/join`, { stamp }, p.token)).http, 200);
  assert.equal((await call('POST', `/v1/lobbies/${code}/sit`, { seat: 's2' }, bo.token)).http, 200);
  // A quick relay match isn't a two-duel one.
  const other = await seat('Ed3');
  const q = await call('POST', '/v1/lobbies', { stamp, duo: true, quick: true }, other.token);
  assert.equal(q.relay, undefined);
  assert.equal((await call('POST', `/v1/lobbies/${code}/start`, {}, ada.token)).status, 'draft');
  const players = [ada, bo, cy, di];
  await draft(code, players);
  for (const p of players) {
    const pv = await call('GET', `/v1/lobbies/${code}`, undefined, p.token);
    p.seat = pv.you;
    p.run = Duo.createLobbyRun(pv.run.warriorId, pv.run.seed, pv.run.duo);
    assert.equal(Duo.isRelay(p.run), true);
    p.run.log = [];
    p.run.ghosts = {};
    p.runId = pv.run.id;
  }
  let met = 0;
  let champs = 0;
  for (let round = 1; round <= 6; round++) {
    clock += 60000;
    for (const p of players) {
      if (p.run.status !== 'shopping') continue;
      // Each pair chooses its own lead, every round: Bo, then Ada, by turns; Cy goes first.
      if (p === bo || p === cy) {
        const lead = p === bo ? round % 2 : p.run.duo.lobby.teams[Duo.teamOf(p.run.duo.lobby, p.seat)].indexOf(p.seat);
        const r = await call('POST', `/v1/lobbies/${code}/face`, { round, face: lead }, p.token);
        assert.equal(r.http, 200, r.error);
        assert.equal(r.lead, lead);
      }
      for (let i = 0; i < Run.RULES.shopSize; i++) Run.buy(p.run, i);
      const r = await call('POST', `/v1/lobbies/${code}/ready`, { round, log: p.run.log, ghosts: p.run.ghosts }, p.token);
      assert.equal(r.http, 200, r.error);
    }
    const out = {};
    for (const p of players) {
      if (p.run.status !== 'shopping') continue;
      const pv = await call('GET', `/v1/lobbies/${code}`, undefined, p.token);
      assert.equal(pv.resolved, round);
      p.run.ghosts = pv.ghosts;
      const leads = pv.ghosts[round].leads;
      assert.ok(leads, 'the leads are served');
      const team = Duo.teamOf(p.run.duo.lobby, p.seat);
      if (p === bo || p === ada) assert.equal(leads[team], round % 2);
      if (Run.championRound(p.run)) champs++;
      const played = Duo.playLobbyRound(p.run);
      // The pair's lead goes first.
      assert.equal(played.fights[0].seat, p.run.duo.lobby.teams[team][leads[team]]);
      out[p.seat] = played;
      const c = await call('POST', `/v1/runs/${p.runId}/check`, { log: p.run.log, ghosts: p.run.ghosts }, p.token);
      assert.equal(c.http, 200, c.error);
    }
    // Partners record one relay; the pair they met, the same duels from the other side.
    for (const [s, o] of Object.entries(out)) {
      const lobby = ada.run.duo.lobby;
      const mate = Duo.mateOf(lobby, s);
      if (out[mate]) assert.deepEqual(out[mate].fights.map((f) => [f.seed, f.result.ticks, f.outcome]), o.fights.map((f) => [f.seed, f.result.ticks, f.outcome]));
      const foeSeat = o.fights[0].opponent.seat;
      if (foeSeat && out[foeSeat]) {
        met++;
        const flip = { win: 'loss', loss: 'win', draw: 'draw' };
        assert.equal(out[foeSeat].team.outcome, flip[o.team.outcome]);
        assert.deepEqual(out[foeSeat].fights.map((f) => [f.seed, f.result.ticks, flip[f.outcome]]), o.fights.map((f) => [f.seed, f.result.ticks, f.outcome]));
      }
    }
  }
  assert.ok(met > 0, 'pairs of players met');
  assert.ok(champs > 0, 'a champion round was played');
  // The watchers' codes replay each duel as it was fought.
  for (let round = 1; round <= 6; round++) {
    const end = await call('GET', `/v1/lobbies/${code}/fights/${round}`, undefined, ada.token);
    assert.equal(end.http, 200, end.error);
    for (const f of end.fights) {
      const d = decodeFight(f.code);
      assert.ok(d.ok);
      const r = simulateFight(d.fight.a, d.fight.b, d.fight.seed, { arena: d.fight.arena });
      assert.equal(r.winner === 'a' ? 'win' : r.winner === 'b' ? 'loss' : 'draw', f.outcome, `round ${round}: ${f.names.a} v ${f.names.b}`);
    }
  }
});
