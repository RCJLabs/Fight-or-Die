/**
 * The Duo run: you and an AI partner against a pair of bots each round
 * (src/data/duo.js). Offline, no server: the run is a solo run (run.js)
 * with `duo: { partner }`, and each round's two duels decide one result,
 * recorded as the team's (recordResult), so lives, wins, spoils and the
 * champions work as they do alone.
 *
 * The partner is a smart bot drafting round after round from a seed of its
 * own (draftBot), so it grows from the build you saw. The pair: the round's
 * opponent (a champion in their rounds, opponentFor otherwise) and a second
 * bot of another warrior. You choose which of them you face, except a
 * champion, who's yours.
 */
import { CHAMPION_RULES } from '../data/champions.js';
import { DUO_RULES } from '../data/duo.js';
import { TEAM_SYNERGIES } from '../data/teams.js';
import { WARRIOR_IDS } from '../data/warriors.js';
import { fightRulesForRun } from './arena.js';
import { championOpponent, draftBot, fightOpponent, opponentFor } from './bot.js';
import { mirrorResult, simulateFight } from './combat.js';
import { rivalFights } from './lobby.js';
import { pairings } from './playon.js';
import { totalWeight } from './fighter.js';
import { decodeBuild } from './replay.js';
import { createRng } from './rng.js';
import * as Run from './run.js';

/** Ways out of a fight alive (data/customs.js), with blood left. */
const OUT_ALIVE = new Set(['yielded', 'first blood', 'missio']);

function shuffled(rng, arr) {
  const out = [...arr];
  for (let i = out.length - 1; i > 0; i--) {
    const j = rng.int(0, i + 1);
    [out[i], out[j]] = [out[j], out[i]];
  }
  return out;
}

/**
 * The warriors a Duo run offers, in roster order: DUO_RULES.offered from the
 * seed, at least minOpen of them in `unlocked` (null: all), swapped in from
 * further down the shuffle as Lobby's draft does.
 */
export function duoOffer(seed, unlocked = null) {
  const pool = shuffled(createRng(`${seed}:duo`), WARRIOR_IDS);
  const field = pool.slice(0, DUO_RULES.offered);
  const open = new Set(unlocked ?? WARRIOR_IDS);
  const need = Math.min(DUO_RULES.minOpen, open.size);
  const extra = pool.slice(DUO_RULES.offered).filter((w) => open.has(w));
  for (let i = field.length - 1; i >= 0 && field.filter((w) => open.has(w)).length < need && extra.length; i--) {
    if (!open.has(field[i])) field[i] = extra.shift();
  }
  const drawn = new Set(field);
  return WARRIOR_IDS.filter((w) => drawn.has(w));
}

/**
 * A Duo run: you as `warriorId`, with `partner` (another warrior). relay:
 * the relay format (DUO_RULES.relay) instead of two duels a round.
 */
export function createDuoRun(warriorId, partner, seed, kit = null, relay = false) {
  if (partner === warriorId || !WARRIOR_IDS.includes(partner)) throw new Error(`bad partner ${partner}`);
  const run = Run.createRun(warriorId, seed, null, 0, null, kit);
  run.duo = relay ? { partner, relay: true } : { partner };
  return run;
}

/** Whether a run is a relay Duo run: offline, or in a relay Duo lobby. */
export const isRelay = (run) => !!run.duo?.relay || !!run.duo?.lobby?.relay;

/** Your partner this round: { warriorId, personality, build }. */
export function partnerOf(run) {
  // Your gifts reach the AI partner's draft at its next round's shop.
  return draftBot(run.duo.partner, run.round, `${run.seed}:partner`, DUO_RULES.partner, null, null, null, null, run.gifts ?? null);
}

/**
 * This round's pair: [first, second] opponents ({ warriorId, personality,
 * build }, a champion with `champion`). The first is a champion in their
 * rounds; the second is a bot of another warrior.
 */
export function pairFor(run) {
  const champ = Run.championRound(run);
  const first = champ ? championOpponent(run.seed, run.round, champ) : opponentFor(run.seed, run.round);
  let second = null;
  for (let i = 0; i < DUO_RULES.pairTries; i++) {
    second = opponentFor(`${run.seed}:pair${i || ''}`, run.round);
    if (second.warriorId !== first.warriorId) break;
  }
  return [first, second];
}

/**
 * Whether you choose this round: your foe, though not against a champion;
 * in a relay, who of you leads, every round.
 */
export function canChoose(run) {
  return isRelay(run) || !Run.championRound(run);
}

/**
 * The round's two duels, set up: [yours, your partner's], each { who,
 * build, opponent, seed }. face: the pair's index of the foe you face (0
 * or 1; a champion is always yours).
 */
export function duoFights(run, face = 0, pair = pairFor(run), partner = partnerOf(run)) {
  const f = !Run.championRound(run) && face === 1 ? 1 : 0;
  return teamUp([
    { who: 'you', build: Run.toBuild(run), opponent: pair[f], seed: `${run.seed}:fight:${run.round}` },
    { who: 'partner', build: partner.build, opponent: pair[1 - f], seed: `${run.seed}:fight:${run.round}:partner` },
  ]);
}

/**
 * The team synergies two partners' builds earn together (data/teams.js),
 * each { id, name, req, effect, active }, active ones first.
 */
export function teamStatus(a, b) {
  const ctx = (x) => ({ warriorId: x.warriorId, loadout: x.loadout, perks: x.perks ?? [], weight: totalWeight(x) });
  const [ca, cb] = [ctx(a), ctx(b)];
  return TEAM_SYNERGIES.map((s) => ({ id: s.id, name: s.name, req: s.req, effect: s.effect, active: s.holds(ca, cb) })).sort(
    (x, y) => Number(y.active) - Number(x.active),
  );
}

/** The ids of the team synergies two builds earn together. */
export const teamSynergies = (a, b) => teamStatus(a, b).filter((s) => s.active).map((s) => s.id);

/** A build with its team synergies alongside partner's (none: the build itself). */
export function withTeam(build, partner) {
  const team = partner ? teamSynergies(build, partner) : [];
  return team.length ? { ...build, team } : build;
}

/**
 * A round's two duels with each pair's team synergies on its builds: yours
 * from your two builds, theirs from their two (a champion has no partner,
 * so none for a champion's side). fights: [yours, your partner's].
 */
export function teamUp(fights) {
  const [x, y] = fights;
  const [ox, oy] = [x.opponent, y.opponent];
  const paired = !ox.champion && !oy.champion;
  return [
    { ...x, build: withTeam(x.build, y.build), opponent: paired ? { ...ox, build: withTeam(ox.build, oy.build) } : ox },
    { ...y, build: withTeam(y.build, x.build), opponent: paired ? { ...oy, build: withTeam(oy.build, ox.build) } : oy },
  ];
}

/** Blood a fight's side `s` ends with: none if they were killed. */
export function bloodLeft(result, s) {
  const died = result.events.some((e) => e.type === 'death' && e.who === s && !OUT_ALIVE.has(e.cause));
  return died ? 0 : result.final[s].blood;
}

/**
 * The round's result from two fights (your side a in each): 'win' 2-0,
 * 'loss' 0-2; a draw counts half; level, the pair with more blood left wins,
 * and equal blood is a draw. Returns { outcome, score: [us, them], blood:
 * [us, them] }.
 */
export function teamOutcome(results) {
  let us = 0;
  let them = 0;
  for (const r of results) {
    if (r.winner === 'a') us += 1;
    else if (r.winner === 'b') them += 1;
    else {
      us += 0.5;
      them += 0.5;
    }
  }
  const blood = [0, 0];
  for (const r of results) {
    blood[0] += bloodLeft(r, 'a');
    blood[1] += bloodLeft(r, 'b');
  }
  let outcome = us > them ? 'win' : us < them ? 'loss' : blood[0] > blood[1] ? 'win' : blood[0] < blood[1] ? 'loss' : 'draw';
  return { outcome, score: [us, them], blood };
}

/** A duel's outcome from your side. */
export function outcomeOf(result) {
  return result.winner === 'a' ? 'win' : result.winner === 'b' ? 'loss' : 'draw';
}

/**
 * Fights the round's two duels and records the team's result, as the game
 * does. Returns { fights: [{ ...duoFights entry, result, outcome }], team }.
 */
export function playDuoRound(run, face = 0) {
  const rules = fightRulesForRun(run);
  const fights = duoFights(run, face).map((f) => {
    const result = simulateFight(f.build, f.opponent.build, f.seed, rules);
    return { ...f, result, outcome: outcomeOf(result) };
  });
  const team = teamOutcome(fights.map((f) => f.result));
  Run.recordResult(run, team.outcome, duoSummary(fights, team), fights[0].opponent.build);
  return { fights, team };
}

// ── The relay (DUO_RULES.relay) ─────────────────────────────────────────────

/**
 * What a relay duel's winner takes into the next: the blood and wounds the
 * duel left side `s` (healed by DUO_RULES.relay.heal), on its build.
 */
export function carryOn(build, result, s) {
  const blood = Math.min(100, bloodLeft(result, s) + DUO_RULES.relay.heal);
  const wounds = Object.fromEntries(Object.entries(result.final[s].wounds).filter(([, l]) => l > 0));
  const out = { ...build };
  delete out.blood;
  delete out.wounds;
  if (blood < 100) out.blood = blood;
  if (Object.keys(wounds).length) out.wounds = wounds;
  return out;
}

/**
 * The relay's line-ups: { ours: [{ who, build }] in the order they go out,
 * theirs: [opponent] }. face 0: you lead; 1: your partner. Builds carry
 * the pairs' team synergies (teamUp). The pair you meet leads with its
 * first: in a champion's round, the champion, with a second foe behind
 * (alone, a champion lost about 80% of relays: npm run sim -- relay).
 */
export function relayLineups(run, face = 0, pair = pairFor(run), partner = partnerOf(run)) {
  const [x, y] = teamUp([
    { who: 'you', build: Run.toBuild(run), opponent: pair[0] },
    { who: 'partner', build: partner.build, opponent: pair[1] },
  ]);
  const ours = face === 1 ? [y, x] : [x, y];
  const theirs = [x.opponent, y.opponent];
  return { ours: ours.map((f) => ({ who: f.who, build: f.build })), theirs };
}

/**
 * A relay between two line-ups (ours: [{ who, build }], theirs: [opponent
 * { warriorId, build, … }]), in order: duel after duel, the winner staying
 * in, until a side has no one left. Duel k's seed is `${seed}:${k}`.
 * Returns { fights: [{ who, build, opponent, seed, result, outcome }],
 * team: { outcome, score: [standing: us, them], blood: [the blood of those
 * standing: us, them] } }; each fight's builds as it was fought (carried
 * blood and wounds on them).
 */
export function relay(ours, theirs, seed, rules = {}) {
  const fights = [];
  let i = 0;
  let j = 0;
  let a = ours[0]?.build;
  let b = theirs[0]?.build;
  while (i < ours.length && j < theirs.length) {
    const fseed = `${seed}:${fights.length}`;
    const result = simulateFight(a, b, fseed, rules);
    const outcome = outcomeOf(result);
    fights.push({ who: ours[i].who, build: a, opponent: { ...theirs[j], build: b }, seed: fseed, result, outcome });
    if (outcome !== 'loss') {
      j++;
      b = theirs[j]?.build;
    }
    if (outcome !== 'win') {
      i++;
      a = ours[i]?.build;
    }
    if (outcome === 'win') a = carryOn(a, result, 'a');
    if (outcome === 'loss') b = carryOn(b, result, 'b');
  }
  const standing = (line, k, cur) => line.slice(k).map((x, n) => (n === 0 ? cur : x.build));
  const left = [standing(ours, i, a), standing(theirs, j, b)];
  const blood = left.map((l) => l.reduce((sum, x) => sum + (x.blood ?? 100), 0));
  const outcome = i < ours.length ? 'win' : j < theirs.length ? 'loss' : 'draw';
  return { fights, team: { outcome, score: [left[0].length, left[1].length], blood } };
}

/** A relay Duo run's round, fought (relay): its line-ups, `face` choosing who of you leads. */
export function relayFights(run, face = 0, pair = pairFor(run), partner = partnerOf(run), rules = fightRulesForRun(run)) {
  const { ours, theirs } = relayLineups(run, face, pair, partner);
  return relay(ours, theirs, `${run.seed}:fight:${run.round}:relay`, rules);
}

/** Fights a relay round and records the team's result. Returns relayFights'. */
export function playRelayRound(run, face = 0) {
  const played = relayFights(run, face);
  Run.recordResult(run, played.team.outcome, relaySummary(played.fights, played.team, run.duo.partner), played.fights[0].opponent.build);
  return played;
}

/**
 * What a relay round adds to the run's history: the first duel's opponent,
 * method and ticks, as a solo round has, and `duo`: your partner, the
 * duels in order ({ who, foe, outcome }), and who was left standing.
 */
export function relaySummary(fights, team, partner) {
  const first = fights[0];
  const mine = first.build.team ?? fights.find((f) => f.who === 'you')?.build.team;
  return {
    opponent: first.opponent.warriorId,
    method: first.result.method,
    ticks: first.result.ticks,
    duo: {
      partner,
      relay: fights.map((f) => ({ who: f.who, foe: f.opponent.warriorId, outcome: f.outcome })),
      left: team.score,
      blood: team.blood,
      ...(mine ? { team: [...mine] } : {}),
    },
  };
}

/**
 * Your partner's gift sent in `round` (served with it in a Duo lobby)
 * arrives after its fights, at your next shop. Call after recording the
 * round; nothing if the run is over or no gift came.
 */
export function receiveServedGift(run, round) {
  const g = run.ghosts?.[String(round)]?.gift;
  if (g && run.status === 'shopping') Run.receiveGift(run, g, run.duo.partner);
}

/**
 * What a Duo round adds to the run's history: your duel's opponent, method
 * and ticks as a solo round has, and `duo`: your partner, their foe, the
 * two duels' outcomes and the blood each pair had left.
 */
export function duoSummary(fights, team) {
  const [mine, theirs] = fights;
  return {
    opponent: mine.opponent.warriorId,
    method: mine.result.method,
    ticks: mine.result.ticks,
    duo: {
      partner: theirs.build.warriorId,
      foe: theirs.opponent.warriorId,
      you: mine.outcome,
      them: theirs.outcome,
      blood: team.blood,
      ...(mine.build.team ? { team: [...mine.build.team] } : {}),
    },
  };
}

// ── Duo lobbies (server/lobbies.js): four pairs, live ──────────────────────
//
// A run in a Duo lobby keeps the lobby as the server dealt it, in
// run.duo.lobby: { seat (yours), order (the eight seats in draft order),
// teams ([[seat, seat] × 4]), picks ({ seat: warriorId }), names? }. Each
// round the pairs meet in a round robin (pairings over the teams); every
// run in the lobby works the round out alike, so the four runs of two pairs
// that meet see the same two duels:
//   - the home pair (alternating each time two pairs meet) chooses the
//     matchup: face 0, their first faces the other pair's first; face 1,
//     their first faces the other's second;
//   - each duel's side a is the seat earlier in the draft order, its seed
//     `${seed}:fight:${round}:${side a's seat}`;
//   - a seat's build is the one the server served for it this round (a
//     player who was ready), or its bot's: the seat's warrior drafted round
//     after round from `${seed}:seat:${seat}`, the same for everyone.
// In a champion's round both of a pair face the champion, each their own
// duel. What the server served is in run.ghosts[round]: { face, builds:
// { seat: { id, name, code } } }.
//
// A relay Duo lobby (lobby.relay) plays each meeting as a relay instead
// (lobbyRelay): each pair chooses its own lead (served as ghosts[round]
// .leads: { team: 0|1, the index in lobby.teams[team] of who goes first }),
// the relay is fought from the home pair's side (side a, seed
// `${seed}:fight:${round}:relay:${home team}:${k}`) and mirrored for the
// away pair, so all four runs see the same duels. In a champion's round a
// pair relays against the champion (drawn for its first seat's warrior)
// and a second foe, as offline.

/** A run in a Duo lobby: your seat's warrior, the lobby as dealt. */
export function createLobbyRun(warriorId, seed, lobby) {
  const mate = mateOf(lobby, lobby.seat);
  if (!mate || lobby.picks[lobby.seat] !== warriorId) throw new Error('bad duo lobby');
  const run = Run.createRun(warriorId, seed);
  run.duo = { partner: lobby.picks[mate], lobby: structuredClone(lobby) };
  return run;
}

/** The pair a seat is in, by index in lobby.teams, or -1. */
export function teamOf(lobby, seat) {
  return lobby.teams.findIndex((t) => t.includes(seat));
}

/** A seat's partner. */
export function mateOf(lobby, seat) {
  const t = lobby.teams[teamOf(lobby, seat)];
  return t ? t.find((s) => s !== seat) ?? null : null;
}

/**
 * Which pairs meet in `round`, and which of each meeting is home:
 * { pairs: { team: other team }, home: { team: true|false } }, or null in a
 * champion's round. The pairs meet in a round robin over rival rounds;
 * the home side alternates each time the same two meet.
 */
export function teamMeetings(lobby, round) {
  if (CHAMPION_RULES.lootRounds.includes(round)) return null;
  const n = lobby.teams.length;
  const k = rivalFights(round);
  const ids = lobby.teams.map((_, i) => String(i));
  const pairs = Object.fromEntries(Object.entries(pairings(ids, k % (n - 1))).map(([a, b]) => [Number(a), Number(b)]));
  const flip = Math.floor(k / (n - 1)) % 2 === 1;
  const home = Object.fromEntries(Object.entries(pairs).map(([a, b]) => [a, (Number(a) < b) !== flip]));
  return { pairs, home };
}

/**
 * A round's two duels for the pair `team` (a team index), its seat first:
 * [{ seats: [ours, theirs], seed, side }], side being ours ('a' or 'b');
 * theirs null in a champion's round. face: the home pair's choice (0, 1).
 * champion: the pair meets a champion anyway (the final, once the pair
 * has its wins: the other pair's runs meet theirs as usual).
 */
export function lobbyDuels(lobby, seed, round, team, face = 0, champion = false) {
  const ours = lobby.teams[team];
  const m = teamMeetings(lobby, round);
  const duel = (u, v) => {
    if (v == null) return { seats: [u, null], seed: `${seed}:fight:${round}:${u}`, side: 'a' };
    const a = lobby.order.indexOf(u) < lobby.order.indexOf(v) ? u : v;
    return { seats: [u, v], seed: `${seed}:fight:${round}:${a}`, side: a === u ? 'a' : 'b' };
  };
  if (!m || champion) return ours.map((u) => duel(u, null));
  const theirs = lobby.teams[m.pairs[team]];
  const f = face === 1 ? 1 : 0;
  // The home pair's first faces the away pair's face-th; the seconds meet.
  const [home, away] = m.home[team] ? [ours, theirs] : [theirs, ours];
  const foe = { [home[0]]: away[f], [away[f]]: home[0], [home[1]]: away[1 - f], [away[1 - f]]: home[1] };
  return ours.map((u) => duel(u, foe[u]));
}

/** A seat's bot: its warrior, drafted round after round from the seat's seed. */
export function seatBot(lobby, seed, seat, round) {
  return draftBot(lobby.picks[seat], round, `${seed}:seat:${seat}`, 'smart');
}

/**
 * A seat's build in the run's round: yours from the run, a served player's
 * from their code, else the seat's bot. Returns { build, served } (the
 * served entry, or null).
 */
export function seatBuild(run, seat, round = run.round) {
  const lobby = run.duo.lobby;
  if (seat === lobby.seat) return { build: Run.toBuild(run), served: null };
  const g = run.ghosts?.[String(round)]?.builds?.[seat];
  if (g?.code) {
    const d = decodeBuild(g.code);
    if (d.ok && d.entry.build.warriorId === lobby.picks[seat]) return { build: d.entry.build, served: g };
  }
  return { build: seatBot(lobby, run.seed, seat, round).build, served: null };
}

/** The home pair's choice this round, as served (0 if none). */
export function lobbyFace(run, round = run.round) {
  return run.ghosts?.[String(round)]?.face === 1 ? 1 : 0;
}

/**
 * The run's round in its Duo lobby, set up: [yours, your partner's], each
 * { who, seat, build, opponent, seed } as duoFights gives, the opponent
 * with its seat, side and the served entry (ghost) if a player's.
 */
export function lobbyFights(run) {
  const lobby = run.duo.lobby;
  const round = run.round;
  const team = teamOf(lobby, lobby.seat);
  const champ = Run.championRound(run);
  // A run's champions leave out its own warrior (Run.championsForRun), so
  // each duel's champion is drawn for the warrior fighting it: both
  // partners' runs see the same two duels.
  const championFor = (u) => championOpponent(run.seed, round, Run.championRound({ ...run, warriorId: lobby.picks[u] }));
  const duels = lobbyDuels(lobby, run.seed, round, team, lobbyFace(run), !!champ);
  const mine = duels.findIndex((d) => d.seats[0] === lobby.seat);
  const fights = [duels[mine], duels[1 - mine]].map((d, i) => {
    const [u, v] = d.seats;
    let opponent;
    if (v == null) opponent = { ...championFor(u), side: 'a' };
    else {
      const b = seatBuild(run, v, round);
      opponent = { warriorId: lobby.picks[v], personality: b.served ? 'ghost' : 'bot', build: b.build, seat: v, side: d.side };
      if (b.served) opponent.ghost = { id: b.served.id ?? null, name: b.served.name ?? null };
    }
    return { who: i === 0 ? 'you' : 'partner', seat: u, build: seatBuild(run, u, round).build, opponent, seed: d.seed };
  });
  return teamUp(fights);
}

/** A pair's lead in a relay Duo lobby's round, as served (0 if none). */
export function lobbyLead(run, team, round = run.round) {
  return run.ghosts?.[String(round)]?.leads?.[team] === 1 ? 1 : 0;
}

/** A pair's line-up in a relay lobby: [{ seat, build, served }] in the order they go out, team synergies on. */
function lobbyLine(run, team, round, lead) {
  const [u, v] = run.duo.lobby.teams[team];
  const [bu, bv] = [seatBuild(run, u, round), seatBuild(run, v, round)];
  const line = [
    { seat: u, served: bu.served, build: withTeam(bu.build, bv.build) },
    { seat: v, served: bv.served, build: withTeam(bv.build, bu.build) },
  ];
  return lead === 1 ? [line[1], line[0]] : line;
}

/**
 * In a relay Duo lobby's champion round, the pair the run's pair relays
 * against: the champion (drawn for its first seat's warrior) and a second
 * foe of another warrior.
 */
export function lobbyChampionPair(run) {
  const lobby = run.duo.lobby;
  const team = teamOf(lobby, lobby.seat);
  const first = championOpponent(run.seed, run.round, Run.championRound({ ...run, warriorId: lobby.picks[lobby.teams[team][0]] }));
  let second = null;
  for (let i = 0; i < DUO_RULES.pairTries; i++) {
    second = opponentFor(`${run.seed}:pair:${team}${i || ''}`, run.round);
    if (second.warriorId !== first.warriorId) break;
  }
  return [{ ...first, side: 'a' }, { ...second, side: 'a' }];
}

/**
 * The run's round in a relay Duo lobby, fought: as relay() gives it, from
 * the run's pair's side: { fights: [{ who, seat, build, opponent (with its
 * seat, side and ghost), seed, result, outcome }], team }.
 */
export function lobbyRelay(run) {
  const lobby = run.duo.lobby;
  const round = run.round;
  const team = teamOf(lobby, lobby.seat);
  const rules = fightRulesForRun(run);
  const champ = Run.championRound(run);
  const m = champ ? null : teamMeetings(lobby, round);
  const ours = lobbyLine(run, team, round, lobbyLead(run, team, round));
  const who = (seat) => (seat === lobby.seat ? 'you' : 'partner');
  const asOpp = (x, side) => ({
    warriorId: lobby.picks[x.seat], personality: x.served ? 'ghost' : 'bot', build: x.build, seat: x.seat, side,
    ...(x.served ? { ghost: { id: x.served.id ?? null, name: x.served.name ?? null } } : {}),
  });
  if (!m) {
    const r = relay(ours.map((x) => ({ who: x.seat, build: x.build })), lobbyChampionPair(run), `${run.seed}:fight:${round}:relay:c${team}`, rules);
    return { fights: r.fights.map((f) => ({ ...f, who: who(f.who), seat: f.who })), team: r.team };
  }
  const other = m.pairs[team];
  const theirs = lobbyLine(run, other, round, lobbyLead(run, other, round));
  const homeTeam = m.home[team] ? team : other;
  const atHome = homeTeam === team;
  const [hl, al] = atHome ? [ours, theirs] : [theirs, ours];
  const bySeat = Object.fromEntries([...ours, ...theirs].map((x) => [x.seat, x]));
  const r = relay(hl.map((x) => ({ who: x.seat, build: x.build })), al.map((x) => ({ warriorId: lobby.picks[x.seat], seat: x.seat, build: x.build })),
    `${run.seed}:fight:${round}:relay:${homeTeam}`, rules);
  const fights = r.fights.map((f) => {
    const [mine, foe] = atHome ? [f.who, f.opponent.seat] : [f.opponent.seat, f.who];
    const result = atHome ? f.result : mirrorResult(f.result);
    return {
      who: who(mine), seat: mine, build: atHome ? f.build : f.opponent.build,
      opponent: { ...asOpp(bySeat[foe], atHome ? 'a' : 'b'), build: atHome ? f.opponent.build : f.build },
      seed: f.seed, result, outcome: outcomeOf(result),
    };
  });
  const flip = { win: 'loss', loss: 'win', draw: 'draw' };
  const t = r.team;
  return { fights, team: atHome ? t : { outcome: flip[t.outcome], score: [t.score[1], t.score[0]], blood: [t.blood[1], t.blood[0]] } };
}

/**
 * Fights the run's round in its Duo lobby and records the pair's result,
 * as verify.js replays it. Each fight's result is from the run's pair's
 * side (fightOpponent mirrors a side b fight). Returns { fights, team }.
 */
export function playLobbyRound(run) {
  if (isRelay(run)) {
    const played = lobbyRelay(run);
    const round = run.round;
    Run.recordResult(run, played.team.outcome, relaySummary(played.fights, played.team, run.duo.partner), played.fights[0].opponent.build);
    receiveServedGift(run, round);
    return played;
  }
  const rules = fightRulesForRun(run);
  const fights = lobbyFights(run).map((f) => {
    const result = fightOpponent(f.build, f.opponent, f.seed, rules);
    return { ...f, result, outcome: outcomeOf(result) };
  });
  const team = teamOutcome(fights.map((f) => f.result));
  const round = run.round;
  Run.recordResult(run, team.outcome, duoSummary(fights, team), fights[0].opponent.build);
  receiveServedGift(run, round);
  return { fights, team };
}
