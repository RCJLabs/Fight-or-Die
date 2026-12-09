import * as teamsData from '../src/data/teams.js';
import { ITEMS } from '../src/data/items/index.js';
import { encodeFight, decodeFight } from '../src/engine/replay.js';
import { deriveFighter } from '../src/engine/fighter.js';
import assert from 'node:assert/strict';
import { test } from 'node:test';

import { DUO_RULES } from '../src/data/duo.js';
import { WARRIOR_IDS } from '../src/data/warriors.js';
import * as Bot from '../src/engine/bot.js';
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
    else {
      // Their pair's team synergies ride on their builds, and nothing else.
      const { team: theirs, ...bare } = fights[0].opponent.build;
      assert.deepEqual({ ...fights[0].opponent, build: bare }, pair[rounds % 2]);
      assert.deepEqual(theirs ?? [], Duo.teamSynergies(pair[0].build, pair[1].build));
    }
    assert.deepEqual(fights[0].build.team ?? [], Duo.teamSynergies(fights[0].build, fights[1].build));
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

// ── Duo lobbies ───────────────────────────────────────────────────────────

import { CHAMPION_RULES } from '../src/data/champions.js';
import { encodeBuild } from '../src/engine/replay.js';
import { replayRun } from '../src/engine/verify.js';

const SEATS8 = ['s1', 's2', 's3', 's4', 's5', 's6', 's7', 's8'];
const TEAMS = [['s1', 's2'], ['s3', 's4'], ['s5', 's6'], ['s7', 's8']];

function duoLobby(seed) {
  const order = ['s5', 's2', 's8', 's1', 's4', 's7', 's3', 's6'];
  const picks = Object.fromEntries(SEATS8.map((s, i) => [s, WARRIOR_IDS[(i * 3 + seed.length) % WARRIOR_IDS.length]]));
  return { order, teams: TEAMS, picks };
}

test('duo lobbies: pairs meet in a round robin, home alternating, every seat in one duel', () => {
  const lobby = { ...duoLobby('x'), seat: 's1' };
  const met = {};
  for (let round = 1; round <= 14; round++) {
    const m = Duo.teamMeetings(lobby, round);
    if (CHAMPION_RULES.lootRounds.includes(round)) {
      assert.equal(m, null);
      continue;
    }
    for (const [a, b] of Object.entries(m.pairs)) {
      assert.equal(m.pairs[b], Number(a));
      assert.notEqual(m.home[a], m.home[b], 'one of each meeting is home');
      const key = [a, b].sort().join();
      (met[key] ??= []).push(m.home[Math.min(Number(a), b)]);
    }
    for (const face of [0, 1]) {
      const seen = new Map();
      for (let t = 0; t < 4; t++) {
        for (const d of Duo.lobbyDuels(lobby, 'seed', round, t, face)) {
          const key = [...d.seats].sort().join();
          if (seen.has(key)) assert.equal(seen.get(key), d.seed, 'both sides fight one duel');
          else seen.set(key, d.seed);
        }
      }
      assert.equal(seen.size, 4, 'four duels, every seat in one');
    }
  }
  for (const homes of Object.values(met)) assert.ok(homes.includes(true) && homes.includes(false), 'home alternates');
});

test('duo lobbies: the runs of a lobby agree on every duel, and the server can replay them', () => {
  const seed = 'duo:live';
  const base = duoLobby(seed);
  const players = ['s1', 's3', 's4', 's6'];
  const runs = Object.fromEntries(players.map((s) => [s, Duo.createLobbyRun(base.picks[s], seed, { ...base, seat: s })]));
  for (const r of Object.values(runs)) r.log = [];
  const faces = {};
  for (let round = 1; round <= 8 && Object.values(runs).some((r) => r.status === 'shopping'); round++) {
    const live = players.filter((s) => runs[s].status === 'shopping' && runs[s].round === round);
    const builds = Object.fromEntries(live.map((s) => [s, { id: `${s}:${round}`, name: s, code: encodeBuild({ build: Run.toBuild(runs[s]), name: s, round }) }]));
    faces[round] = round % 2;
    for (const s of live) {
      runs[s].ghosts ??= {};
      runs[s].ghosts[round] = { face: faces[round], builds: Object.fromEntries(Object.entries(builds).filter(([x]) => x !== s)) };
    }
    const results = {};
    for (const s of live) results[s] = Duo.playLobbyRound(runs[s]);
    for (const s of live) {
      const { fights, team } = results[s];
      // Each duel is seen alike by whoever else is in it.
      for (const f of fights) {
        for (const t of live) {
          if (t === s) continue;
          const g = results[t].fights.find((x) => x.seat === f.opponent.seat && x.opponent.seat === f.seat);
          if (!g) continue;
          assert.equal(g.seed, f.seed);
          assert.equal(g.result.ticks, f.result.ticks);
          assert.equal(g.outcome, { win: 'loss', loss: 'win', draw: 'draw' }[f.outcome]);
        }
      }
      // Partners see both duels alike, a champion's round included (each
      // duel's champion is drawn for its fighter, whoever's run it is).
      const mate = Duo.mateOf(base, s);
      if (results[mate]) {
        for (const f of fights) {
          const g = results[mate].fights.find((x) => x.seat === f.seat);
          assert.equal(g.opponent.warriorId, f.opponent.warriorId, `round ${round}: ${f.seat}'s foe`);
          assert.equal(g.result.ticks, f.result.ticks);
          assert.equal(g.outcome, f.outcome);
        }
      }
      // Partners record one result; pairs that met, opposite ones.
      if (results[mate]) assert.equal(results[mate].team.outcome, team.outcome);
      const foe = fights[0].opponent.seat;
      if (foe && results[foe]) assert.equal(results[foe].team.outcome, { win: 'loss', loss: 'win', draw: 'draw' }[team.outcome]);
    }
  }
  // The server's replay agrees with each run.
  for (const s of players) {
    const r = runs[s];
    const fightsLogged = r.log.filter((op) => op[0] === 'fight').length;
    assert.ok(fightsLogged > 0);
    const out = replayRun({ seed, warriorId: base.picks[s], duo: { ...base, seat: s }, log: r.log, ghosts: r.ghosts });
    assert.ok(out.ok, out.error);
    assert.equal(out.run.wins, r.wins);
    assert.equal(out.run.lives, r.lives);
  }
});

test('duo lobbies: a pair that has its wins faces the final champion, both of them', () => {
  const base = duoLobby('final');
  const run = Duo.createLobbyRun(base.picks.s3, 'duo:final', { ...base, seat: 's3' });
  run.round = 12;
  run.wins = Run.RULES.winsToFinish;
  const fights = Duo.lobbyFights(run);
  assert.equal(Run.championRound(run).kind, 'final');
  for (const f of fights) assert.ok(f.opponent.champion, 'the champion');
  assert.deepEqual(fights.map((f) => f.seat), ['s3', 's4']);
  const { team } = Duo.playLobbyRound(run);
  assert.equal(run.status, 'won');
  assert.equal(run.crowned, team.outcome === 'win');
});

test('team synergies: each holds either way round, codes carry them, and they change the fight', () => {
  const T = teamsData;
  const build = (warriorId, slots) => ({ warriorId, loadout: Object.fromEntries(Object.entries(slots).map(([k, id]) => [k, { id, q: 1 }])), perks: [], tactics: {} });
  const pick = (pred) => Object.values(ITEMS).find(pred).id;
  const shield = pick((it) => it.kind === 'shield' && it.culture === 'ming');
  const bow = pick((it) => it.slot === 'ranged' && it.culture === 'joseon');
  const main = (c) => pick((it) => it.slot === 'main' && it.culture === c);
  const a = build('ming', { main: main('ming'), shield });
  const b = build('joseon', { main: main('joseon'), ranged: bow });
  const ab = Duo.teamSynergies(a, b);
  assert.deepEqual(ab, Duo.teamSynergies(b, a));
  assert.ok(ab.includes('shield-and-bow') && ab.includes('old-allies'), ab.join());
  // Both carrying a bow: no Shield and bow.
  const a2 = { ...a, loadout: { ...a.loadout, ranged: { id: bow, q: 1 } } };
  assert.ok(!Duo.teamSynergies(a2, b).includes('shield-and-bow'));
  assert.ok(T.ALLIES.every((x) => x.note && x.pair.length === 2 && x.pair.every((w) => WARRIOR_IDS.includes(w))));
  // A fight code keeps them, supplies or none.
  const teamed = Duo.withTeam(a, b);
  for (const x of [teamed, { ...teamed, supplies: ['whetstone'] }]) {
    const code = encodeFight({ a: x, b, seed: 's' });
    assert.deepEqual(decodeFight(code).fight.a.team, ab);
  }
  assert.notDeepEqual(deriveFighter(teamed).mods, deriveFighter(a).mods);
});

test("duo lobbies: in a champion's round each duel's champion is its fighter's, in either partner's run", () => {
  // A lobby whose partners s3 and s4 would draw different champions.
  let seed = null;
  let base = null;
  for (let i = 0; i < 200 && !seed; i++) {
    const b = duoLobby(`champ${i}`);
    const [x, y] = [Run.createRun(b.picks.s3, `champ${i}`), Run.createRun(b.picks.s4, `champ${i}`)];
    if (Run.championsForRun(x).loot[0] !== Run.championsForRun(y).loot[0]) [seed, base] = [`champ${i}`, b];
  }
  assert.ok(seed, 'a lobby whose partners draw different champions');
  const round = CHAMPION_RULES.lootRounds[0];
  const [r3, r4] = ['s3', 's4'].map((s) => Object.assign(Duo.createLobbyRun(base.picks[s], seed, { ...base, seat: s }), { round }));
  const [f3, f4] = [Duo.lobbyFights(r3), Duo.lobbyFights(r4)];
  for (const f of f3) {
    const g = f4.find((x) => x.seat === f.seat);
    assert.ok(f.opponent.champion);
    assert.equal(g.opponent.champion.id, f.opponent.champion.id);
    assert.equal(g.seed, f.seed);
  }
  assert.notEqual(f3[0].opponent.champion.id, f3[1].opponent.champion.id);
});

test('gifts: one a round to the AI partner, gold or gear, reaching its next shop', () => {
  const run = Duo.createDuoRun('viking', 'samurai', 'duo:gifts');
  run.log = [];
  for (let i = 0; i < Run.RULES.shopSize; i++) Run.buy(run, i);
  assert.equal(Run.giftGold(run, 0).ok, false);
  assert.equal(Run.giftGold(run, DUO_RULES.gift.maxGold + 1).ok, false);
  const gold = run.gold;
  const before = Duo.partnerOf(run).build;
  assert.equal(Run.giftGold(run, 1).ok, true);
  assert.equal(run.gold, gold - 1);
  assert.equal(Run.giftGold(run, 1).ok, false, 'one gift a round');
  // This round's partner is as it was: the gift reaches its next shop.
  assert.deepEqual(Duo.partnerOf(run).build, before);
  Duo.playDuoRound(run, 0);
  // Gear: the slot empties, the partner wears it (stars kept) next round.
  const slot = ['main', 'dagger', 'ranged', 'shield'].find((x) => run.loadout[x]);
  const given = { ...run.loadout[slot] };
  assert.equal(Run.giftSlot(run, slot).ok, true);
  assert.equal(run.loadout[slot], null);
  assert.deepEqual(run.gifts[run.round], { item: given });
  Duo.playDuoRound(run, 0);
  if (run.status === 'shopping') {
    const p = Duo.partnerOf(run).build;
    const plain = Bot.draftBot('samurai', run.round, `${run.seed}:partner`, DUO_RULES.partner).build;
    assert.notDeepEqual(p, plain, 'the gifts change the partner');
  }
  // A Duo lobby's bot partner takes no gifts; a run not in a pair, none.
  const base = duoLobby('gift');
  const lr = Duo.createLobbyRun(base.picks.s1, 'duo:gift', { ...base, seat: 's1' });
  assert.match(Run.giftRefusal(lr), /bot/);
  const lp = Duo.createLobbyRun(base.picks.s1, 'duo:gift', { ...base, seat: 's1', names: { s1: 'Ada', s2: 'Bo' } });
  assert.equal(Run.giftRefusal(lp), null);
  assert.match(Run.giftRefusal(Run.createRun('viking', 'solo')), /partners/);
  // The log replays the gifts' gold (verify.js ACTIONS).
  assert.ok(run.log.some((op) => op[0] === 'giftGold') && run.log.some((op) => op[0] === 'giftSlot'));
});

test('gifts: a served gift arrives after the round, gear as a free pick that keeps its stars', () => {
  const base = duoLobby('recv');
  const lobby = { ...base, seat: 's1', names: { s1: 'Ada', s2: 'Bo' } };
  const run = Duo.createLobbyRun(base.picks.s1, 'duo:recv', lobby);
  const id = Object.values(ITEMS).find((it) => it.slot === 'main' && it.culture === 'knight').id;
  run.ghosts = { 1: { face: 0, builds: {}, gift: { item: { id, q: 2 } } } };
  Duo.playLobbyRound(run);
  if (run.status !== 'shopping') return;
  const d = run.discoveries.find((x) => x.reason === 'gift');
  assert.deepEqual(d.options, [id]);
  while (run.discoveries[0] !== d) Run.skipDiscovery(run);
  assert.equal(Run.pickDiscovery(run, 0).ok, true);
  assert.deepEqual(run.loadout.main, { id, q: 2 });
  assert.equal(Run.validGift({ gold: 99 }), false);
  assert.equal(Run.validGift({ item: { id: 'nope', q: 1 } }), false);
});

test('relay: the winner stays in with the blood and wounds the duel left, until a pair has no one left', () => {
  for (let k = 0; k < 12; k++) {
    const run = Duo.createDuoRun('viking', 'samurai', `relay:t:${k}`, null, true);
    assert.equal(Duo.isRelay(run), true);
    for (let r = 0; r < 4 + (k % 5); r++) Duo.playRelayRound(run, r % 2);
    if (run.status !== 'shopping') continue;
    assert.equal(Duo.canChoose(run), true, 'a relay chooses who leads every round');
    for (const face of [0, 1]) {
      const { ours, theirs } = Duo.relayLineups(run, face);
      assert.deepEqual(ours.map((x) => x.who), face ? ['partner', 'you'] : ['you', 'partner']);
      assert.equal(theirs.length, 2);
      const { fights, team } = Duo.relayFights(run, face);
      assert.deepEqual(Duo.relayFights(run, face), { fights, team }, 'deterministic');
      assert.ok(fights.length >= 2 && fights.length <= 3);
      assert.equal(fights[0].who, ours[0].who);
      assert.equal(fights[0].build.blood, undefined, 'the first duel starts fresh');
      for (let n = 1; n < fights.length; n++) {
        const [prev, f] = [fights[n - 1], fights[n]];
        if (prev.outcome === 'win') {
          assert.equal(f.who, prev.who, 'the winner stays in');
          const left = Duo.bloodLeft(prev.result, 'a');
          assert.equal(f.build.blood ?? 100, left);
          for (const [loc, l] of Object.entries(prev.result.final.a.wounds)) assert.equal(f.build.wounds?.[loc] ?? 0, l);
        } else if (prev.outcome === 'loss') {
          assert.notEqual(f.who, prev.who);
          assert.equal(f.opponent.build.blood ?? 100, Duo.bloodLeft(prev.result, 'b'), 'their winner stays in too');
        }
      }
      const wins = fights.filter((f) => f.outcome === 'win').length;
      const losses = fights.filter((f) => f.outcome === 'loss').length;
      const draws = fights.length - wins - losses;
      assert.deepEqual(team.score, [2 - losses - draws, 2 - wins - draws]);
      assert.equal(team.outcome, team.score[0] > 0 ? 'win' : team.score[1] > 0 ? 'loss' : 'draw');
    }
  }
});

test("relay: a champion leads its pair, and a relay round goes in the run's history", () => {
  let champs = 0;
  for (let k = 0; k < 30 && champs < 2; k++) {
    const run = Duo.createDuoRun('knight', 'mongol', `relay:c:${k}`, null, true);
    while (run.status === 'shopping') {
      const champ = Run.championRound(run);
      const before = run.history.length;
      const played = Duo.playRelayRound(run, run.round % 2);
      const h = run.history[before];
      assert.equal(h.outcome, played.team.outcome);
      assert.equal(h.duo.partner, 'mongol');
      assert.deepEqual(h.duo.relay, played.fights.map((f) => ({ who: f.who, foe: f.opponent.warriorId, outcome: f.outcome })));
      assert.deepEqual(h.duo.left, played.team.score);
      if (champ) {
        champs++;
        assert.ok(played.fights[0].opponent.champion, 'the champion leads');
        assert.equal(h.champion, champ.id);
      }
    }
  }
  assert.ok(champs > 0, 'met a champion');
  // Two duels a round is the default.
  assert.equal(Duo.isRelay(Duo.createDuoRun('knight', 'mongol', 'x')), false);
});
