/**
 * The lobby plays on: the six seats of a solo run's lobby (you and your
 * five rivals, lobby.js) as a tournament, round by round, so that when
 * your run is over you can watch the rivals fight on until it's decided.
 *
 * Each seat keeps a record like a run's (RULES.lives, winsToFinish):
 *  - Your rounds are your run's history. A rival you met (not a champion,
 *    not a ghost in its place) takes the mirror of your result.
 *  - The rivals you didn't meet fight each other, paired by the round robin
 *    over the seats that live lobbies use (server/lobbies.js), its order set
 *    so that your pairing is the rival rivalFor gives. A rival whose partner
 *    is you (when you fought a ghost or a champion, or after your run), or a
 *    seat that's done, meets a field bot (bot.js opponentFor) instead.
 *  - Loot rounds are the champions' (CHAMPION_RULES.lootRounds): the rivals
 *    meet theirs off stage (draftRun gives them the relic), and nothing
 *    changes in the table.
 *  - A rival with winsToFinish wins meets the run's final champion next:
 *    a win crowns them, and either way they're done.
 *  - A loss spared by the crowd (the munus, method 'missio') costs no life.
 *
 * A rival's build each round is the one you'd have met (rivalOpponent),
 * battle order made for no one in particular. Every fight is deterministic
 * in the run's seed, so the table is the same wherever it's computed.
 *
 * playOn(run) gives { seats, rounds, places } (below); playOnRound steps
 * it a round at a time, for a client that spreads the work over frames.
 */
import { CHAMPION_RULES } from '../data/champions.js';
import { customFor, arenaFor } from './arena.js';
import { championOpponent, opponentFor, rivalOpponent } from './bot.js';
import { simulateFight } from './combat.js';
import { PLAYER, rivalFights } from './lobby.js';
import { RULES, championsForRun, heroicRules } from './run.js';

/** Rounds after which the lobby stops, decided or not. */
export const PLAY_ON_MAX_ROUNDS = 40;

/**
 * The seats in the order the round robin takes them, so that in rival
 * fight k the round robin pairs you with lobby.rivals[k % 5] (rivalFor).
 */
export function roundRobinOrder(lobby) {
  const n = lobby.rivals.length;
  return [PLAYER, ...lobby.rivals.map((_, j) => lobby.rivals[(j + 1) % n].seat)];
}

/** The round robin over `order` for rival fight k: { seat: partner }. */
export function pairings(order, k) {
  const n = order.length;
  const rest = order.slice(1);
  const turn = k % (n - 1);
  const ring = [order[0], ...rest.slice(turn), ...rest.slice(0, turn)];
  const out = {};
  for (let i = 0; i < n / 2; i++) {
    out[ring[i]] = ring[n - 1 - i];
    out[ring[n - 1 - i]] = ring[i];
  }
  return out;
}

/**
 * The tournament before its first round. seats: { seat: { seat, warriorId,
 * name?, style?, nemesis?, wins, losses, draws, lives, status: 'playing' |
 * 'out' | 'done', crowned, until } }, `until` the last round it fought.
 */
export function playOnStart(run) {
  const seats = {
    [PLAYER]: { seat: PLAYER, warriorId: run.warriorId, wins: 0, losses: 0, draws: 0, lives: RULES.lives + heroicRules(run.heroic ?? 0).lives, status: 'playing', crowned: false, until: 0 },
  };
  for (const r of run.lobby.rivals) {
    seats[r.seat] = {
      seat: r.seat,
      warriorId: r.warriorId,
      ...(r.name ? { name: r.name } : {}),
      ...(r.style ? { style: r.style } : {}),
      ...(r.nemesis ? { nemesis: true } : {}),
      wins: 0,
      losses: 0,
      draws: 0,
      lives: RULES.lives,
      status: 'playing',
      crowned: false,
      until: 0,
    };
  }
  return { seed: String(run.seed), round: 0, order: roundRobinOrder(run.lobby), seats, rounds: [] };
}

/** True when no seat is still playing, or the rounds ran out. */
export function playOnDone(state) {
  return Object.values(state.seats).every((s) => s.status !== 'playing') || state.round >= PLAY_ON_MAX_ROUNDS;
}

/** A seat's result counted in the table. */
function count(seat, outcome, method, round, final) {
  seat.until = round;
  if (final) {
    seat.crowned = outcome === 'win';
    seat.status = 'done';
    return;
  }
  if (outcome === 'win') seat.wins++;
  else if (outcome === 'loss') {
    seat.losses++;
    if (method !== 'missio') seat.lives--;
  } else seat.draws++;
  if (seat.lives <= 0) seat.status = 'out';
}

const flip = (o) => (o === 'win' ? 'loss' : o === 'loss' ? 'win' : 'draw');

/**
 * Plays the next round. Its record in state.rounds: { round, loot, fights:
 * [{ a, b, outcome, method, ticks, fight }] }, `a` a rival seat (or you),
 * `b` a seat, 'field' (a bot) or 'champion' (the final champion), outcome
 * from a's side; `fight` (rivals' fights only) { a, b, seed, arena, custom? }
 * with both builds, enough to show it or encode it (replay.js encodeFight).
 */
export function playOnRound(state, run) {
  const round = ++state.round;
  const mut = run.mutator ?? null;
  const heroic = run.heroic ?? 0;
  const custom = customFor(mut);
  const arena = arenaFor(run.seed, round, mut);
  const seats = state.seats;
  const rec = { round, loot: CHAMPION_RULES.lootRounds.includes(round), fights: [] };
  state.rounds.push(rec);

  // You: the run's own round, while it lasts.
  const you = seats[PLAYER];
  const h = run.history.find((x) => x.round === round);
  let met = null;
  if (h && you.status === 'playing') {
    // A loot champion changes nothing in the table, as in the run.
    const final = h.champion != null && h.champion === championsForRun(run).final;
    if (h.champion != null && !final) you.until = round;
    else count(you, h.outcome, h.method, round, final);
    if (h.champion == null && h.ghost == null && run.lobby) {
      const rivals = run.lobby.rivals;
      met = rivals[rivalFights(round) % rivals.length].seat;
    }
    rec.fights.push({ a: PLAYER, b: h.champion != null ? 'champion' : h.ghost != null ? 'ghost' : met, outcome: h.outcome, method: h.method ?? null, ticks: h.ticks ?? 0 });
    if (met && seats[met].status === 'playing') count(seats[met], flip(h.outcome), h.method, round, false);
  } else if (you.status === 'playing') {
    // The run ended before this round without a record (it can't, but a
    // table must still end).
    you.status = run.status === 'won' ? 'done' : 'out';
    you.crowned = !!run.crowned;
  }
  if (rec.loot) return rec;

  // The rivals: the round robin, skipping anyone done or already fought.
  const pairs = pairings(state.order, rivalFights(round));
  const seen = new Set([PLAYER, ...(met ? [met] : [])]);
  const buildOf = (seat) => rivalOpponent(run.seed, run.lobby.rivals.find((r) => r.seat === seat), round, null, heroic, mut);
  const finals = championsForRun(run).final;
  for (const seat of state.order) {
    if (seen.has(seat) || seats[seat].status !== 'playing') continue;
    seen.add(seat);
    const s = seats[seat];
    const partner = pairs[seat];
    const atFinal = s.wins >= RULES.winsToFinish;
    let b;
    let other;
    if (atFinal) {
      b = 'champion';
      other = championOpponent(run.seed, round, { id: finals, kind: 'final' }, heroic, mut);
    } else if (partner !== PLAYER && !seen.has(partner) && seats[partner].status === 'playing' && seats[partner].wins < RULES.winsToFinish) {
      b = partner;
      seen.add(partner);
      other = buildOf(partner);
    } else {
      b = 'field';
      other = opponentFor(`${run.seed}:field:${seat}`, round, null, heroic, mut);
    }
    const mine = buildOf(seat);
    const seed = `${run.seed}:lobby:${round}:${seat}`;
    const r = simulateFight(mine.build, other.build, seed, custom ? { arena, custom } : { arena });
    const outcome = r.winner === 'a' ? 'win' : r.winner === 'b' ? 'loss' : 'draw';
    count(s, outcome, r.method, round, atFinal);
    if (b !== 'champion' && b !== 'field') count(seats[b], flip(outcome), r.method, round, false);
    rec.fights.push({
      a: seat,
      b,
      ...(b === 'field' ? { bWarrior: other.warriorId } : {}),
      outcome,
      method: r.method,
      ticks: r.ticks,
      fight: { a: mine.build, b: other.build, seed, arena, ...(custom ? { custom } : {}) },
    });
  }
  return rec;
}

/**
 * Where each seat finished: the crowned first, then by wins, then the
 * longer stay, then fewer losses, then draft order. [seat, …].
 */
export function places(state) {
  const crowned = (s) => (s.crowned ? 1 : 0);
  return state.order
    .map((seat, i) => ({ s: state.seats[seat], i }))
    .sort((x, y) => crowned(y.s) - crowned(x.s) || y.s.wins - x.s.wins || y.s.until - x.s.until || x.s.losses - y.s.losses || x.i - y.i)
    .map((x) => x.s.seat);
}

/** The whole tournament for a finished run with a lobby: { seats, rounds, places, round }. */
export function playOn(run) {
  const state = playOnStart(run);
  while (!playOnDone(state)) playOnRound(state, run);
  return { ...state, places: places(state) };
}
