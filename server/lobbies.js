/**
 * Live lobbies: up to six players draft together and play their runs on one
 * clock, meeting each other (docs/MULTIPLAYER.md, Live lobbies).
 *
 * A lobby's six seats draft in a seeded order from ten warriors, one pick
 * each; bots take the seats nobody sits in, and a player who runs out of
 * time gets their seat's favourite. Every run in the lobby shares one seed,
 * so each round's battlefield and fight seed are the same for everyone.
 *
 * Pairings are a round robin (the circle method) over the seats in draft
 * order, so each rival fight k pairs every seat with one other, and the two
 * agree: seat i's k-th rival is j exactly when j's is i. Each player's run
 * lists its rivals in that order (lobbyFor), so lobby.js rivalFor names the
 * same seat the server pairs. When both seats are players who are ready,
 * each is served the other's build for the round, the earlier seat in the
 * draft order fighting as side a: both see one fight. Otherwise the run
 * meets its rival bot, as offline. Champion rounds are everyone's own.
 *
 * Lobbies live in memory: a restart ends them, and their runs go on as
 * ordinary online runs (every round is still checked).
 */
import { CHAMPION_RULES } from '../src/data/champions.js';
import { WARRIOR_IDS } from '../src/data/warriors.js';
import { rivalFights } from '../src/engine/lobby.js';
import { createRng } from '../src/engine/rng.js';

export const SEATS = ['s1', 's2', 's3', 's4', 's5', 's6'];
export const LOBBY_RULES = {
  /** Warriors a lobby's draft offers. */
  offered: 10,
  /** Time for a player's draft pick. */
  pickMs: 25000,
  /** Time to shop for round 1, from the draft's end. */
  firstRoundMs: 90000,
  /** Time from one round's fights to the next round's: watching and shopping. */
  roundMs: 120000,
  /** A quick match starts this long after its second player joins. */
  quickStartMs: 30000,
  /** A lobby nobody has touched for this long is forgotten. */
  idleMs: 30 * 60000,
  /** The last round a lobby plays. */
  maxRound: 30,
};

const CODE_CHARS = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

function shuffled(rng, arr) {
  const a = [...arr];
  for (let i = a.length - 1; i > 0; i--) {
    const j = rng.int(0, i + 1);
    [a[i], a[j]] = [a[j], a[i]];
  }
  return a;
}

const isLoot = (round) => CHAMPION_RULES.lootRounds.includes(round);

/**
 * The round robin: the order's seats paired for rival fight k (0–4).
 * Returns { seat: rival seat }.
 */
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
 * The lobby a seat's run starts with (run.js createRun): its own seat is
 * 'you', the others r1–r5 in draft order, and its rivals in round-robin
 * order, each with its warrior and, for players, their name.
 */
export function lobbyFor(lobby, seat) {
  const label = {};
  let r = 0;
  for (const s of lobby.order) label[s] = s === seat ? 'you' : `r${++r}`;
  const rivals = [];
  for (let k = 0; k < lobby.order.length - 1; k++) {
    const s = pairings(lobby.order, k)[seat];
    const rival = { seat: label[s], warriorId: lobby.picks[s] };
    const who = lobby.seats[s];
    if (who) rival.name = who.name;
    rivals.push(rival);
  }
  return { order: lobby.order.map((s) => label[s]), rivals };
}

/**
 * The lobbies, in memory.
 * @param {{ now: () => number, random: () => number }} clock
 */
export function createLobbies({ now, random }) {
  const lobbies = new Map();

  function newCode() {
    for (let tries = 0; ; tries++) {
      let c = '';
      for (let i = 0; i < 5; i++) c += CODE_CHARS[Math.floor(random() * CODE_CHARS.length)];
      if (tries > 20) c += tries;
      if (!lobbies.has(c)) return c;
    }
  }

  function forget() {
    for (const [code, l] of lobbies) if (now() - l.touched > LOBBY_RULES.idleMs) lobbies.delete(code);
  }

  /** A new lobby, its host sitting in it. */
  function create(player, { quick = false, stamp, seed }) {
    forget();
    const code = newCode();
    const lobby = {
      code, stamp, seed, quick, host: player.id, status: 'open', created: now(), touched: now(), startAt: null,
      // seat → { id, name, runId, state } for players; bots have none.
      seats: {}, joinOrder: [], order: null, offered: null, prefs: null, picks: {}, turn: 0, pickBy: null,
      round: 0, deadline: null,
    };
    lobbies.set(code, lobby);
    join(lobby, player);
    return lobby;
  }

  /** An open quick match to join, if any, with these rules. */
  function openQuick(stamp, playerId) {
    forget();
    for (const l of lobbies.values()) {
      if (l.quick && l.status === 'open' && l.stamp === stamp && l.joinOrder.length < SEATS.length && !l.joinOrder.includes(playerId)) return l;
    }
    return null;
  }

  function get(code) {
    return lobbies.get(String(code ?? '').toUpperCase()) ?? null;
  }

  function seatOf(lobby, playerId) {
    return Object.keys(lobby.seats).find((s) => lobby.seats[s].id === playerId) ?? null;
  }

  /** Sits a player down, before the draft. Returns an error or null. */
  function join(lobby, player) {
    if (seatOf(lobby, player.id)) return null;
    if (lobby.status !== 'open') return 'That lobby has started.';
    if (lobby.joinOrder.length >= SEATS.length) return 'That lobby is full.';
    const seat = SEATS[lobby.joinOrder.length];
    lobby.seats[seat] = { id: player.id, name: player.name, runId: null, state: 'waiting' };
    lobby.joinOrder.push(player.id);
    lobby.touched = now();
    if (lobby.quick && lobby.joinOrder.length === 2) lobby.startAt = now() + LOBBY_RULES.quickStartMs;
    if (lobby.joinOrder.length === SEATS.length) start(lobby);
    return null;
  }

  /** Leaves: before the draft the seat empties; after it, a bot takes over. */
  function leave(lobby, playerId) {
    const seat = seatOf(lobby, playerId);
    if (!seat) return;
    lobby.touched = now();
    if (lobby.status === 'open') {
      // Seats close up, so players stay in s1, s2, … in join order.
      const left = lobby.joinOrder.filter((id) => id !== playerId).map((id) => lobby.seats[seatOf(lobby, id)]);
      lobby.seats = {};
      left.forEach((p, i) => (lobby.seats[SEATS[i]] = p));
      lobby.joinOrder = left.map((p) => p.id);
      if (!left.length) lobbies.delete(lobby.code);
      else if (lobby.host === playerId) lobby.host = left[0].id;
      if (lobby.quick && left.length < 2) lobby.startAt = null;
      return;
    }
    const s = lobby.seats[seat];
    if (s.state !== 'out') s.state = 'left';
    advance(lobby);
  }

  /** The draft begins: seats in a seeded order, ten warriors offered. */
  function start(lobby) {
    if (lobby.status !== 'open') return;
    const rng = createRng(`${lobby.seed}:live`);
    lobby.order = shuffled(rng, SEATS);
    const drawn = new Set(shuffled(rng, WARRIOR_IDS).slice(0, LOBBY_RULES.offered));
    lobby.offered = WARRIOR_IDS.filter((w) => drawn.has(w));
    lobby.prefs = Object.fromEntries(SEATS.map((s) => [s, shuffled(rng, lobby.offered)]));
    lobby.status = 'draft';
    lobby.pickBy = now() + LOBBY_RULES.pickMs;
    lobby.touched = now();
    advance(lobby);
  }

  const available = (lobby) => lobby.offered.filter((w) => !Object.values(lobby.picks).includes(w));
  /** A seat's player, while they still play in the lobby. */
  const active = (lobby, seat) => {
    const s = lobby.seats[seat];
    return s && (s.state === 'playing' || s.state === 'ready' || s.state === 'waiting') ? s : null;
  };

  /** A pick for the seat on the clock. Returns an error or null. */
  function pick(lobby, playerId, warriorId) {
    advance(lobby);
    if (lobby.status !== 'draft') return 'The draft is over.';
    const seat = lobby.order[lobby.turn];
    if (lobby.seats[seat]?.id !== playerId) return 'Not your pick.';
    if (!available(lobby).includes(warriorId)) return 'Already taken.';
    lobby.picks[seat] = warriorId;
    lobby.turn++;
    lobby.pickBy = now() + LOBBY_RULES.pickMs;
    lobby.touched = now();
    advance(lobby);
    return null;
  }

  /**
   * Moves the lobby on to now: a quick match that's waited long enough
   * starts, bots and players out of time pick, and a round whose players are
   * all ready (or whose time is up) is paired. onDraft(lobby) starts the
   * players' runs; onRound(lobby, round, serve) records what each is served.
   */
  let hooks = { onDraft: () => {}, onRound: () => {} };
  function advance(lobby) {
    if (lobby.status === 'open' && lobby.startAt != null && now() >= lobby.startAt) start(lobby);
    if (lobby.status === 'draft') {
      while (lobby.turn < lobby.order.length) {
        const seat = lobby.order[lobby.turn];
        const player = active(lobby, seat);
        if (player && now() < lobby.pickBy) break;
        const free = available(lobby);
        lobby.picks[seat] = lobby.prefs[seat].find((w) => free.includes(w));
        lobby.turn++;
        lobby.pickBy = now() + LOBBY_RULES.pickMs;
      }
      if (lobby.turn >= lobby.order.length) {
        lobby.status = 'play';
        lobby.round = 1;
        lobby.deadline = now() + LOBBY_RULES.firstRoundMs;
        for (const s of Object.values(lobby.seats)) if (s.state === 'waiting') s.state = 'playing';
        hooks.onDraft(lobby);
      }
    }
    if (lobby.status === 'play') {
      const players = SEATS.filter((s) => active(lobby, s));
      if (!players.length || lobby.round > LOBBY_RULES.maxRound) {
        lobby.status = 'done';
        return;
      }
      const allReady = players.every((s) => lobby.seats[s].state === 'ready');
      if (allReady || now() >= lobby.deadline) resolve(lobby);
    }
  }

  /** Pairs the round's ready players and opens the next round. */
  function resolve(lobby) {
    const round = lobby.round;
    const ready = SEATS.filter((s) => lobby.seats[s]?.state === 'ready');
    // Whoever wasn't ready in time leaves the lobby; their run plays on alone.
    for (const s of SEATS) if (lobby.seats[s]?.state === 'playing') lobby.seats[s].state = 'dropped';
    const serve = [];
    if (!isLoot(round)) {
      const pairs = pairings(lobby.order, rivalFights(round) % (lobby.order.length - 1));
      for (const s of ready) {
        const t = pairs[s];
        if (!ready.includes(t)) continue;
        serve.push({ seat: s, runId: lobby.seats[s].runId, against: t, theirRunId: lobby.seats[t].runId,
          side: lobby.order.indexOf(s) < lobby.order.indexOf(t) ? 'a' : 'b' });
      }
    }
    hooks.onRound(lobby, round, serve);
    lobby.resolved = round;
    lobby.round++;
    lobby.deadline = now() + LOBBY_RULES.roundMs;
    for (const s of ready) lobby.seats[s].state = 'playing';
  }

  /** A player's run ended: their seat is out. */
  function runOver(lobby, playerId) {
    const seat = seatOf(lobby, playerId);
    if (!seat || !active(lobby, seat)) return;
    lobby.seats[seat].state = 'out';
    advance(lobby);
  }

  /** Lobbies a run is in, by run id. */
  function byRun(runId) {
    for (const l of lobbies.values()) for (const s of Object.values(l.seats)) if (s.runId === runId) return l;
    return null;
  }

  return {
    create, openQuick, get, join, leave, start, pick, advance, runOver, byRun, seatOf, active, available,
    setHooks: (h) => (hooks = h),
    size: () => lobbies.size,
  };
}
