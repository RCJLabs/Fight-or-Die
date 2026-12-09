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
 *
 * A Duo lobby (duo: true) seats eight as four pairs: s1+s2, s3+s4, s5+s6,
 * s7+s8. Players spread over the pairs as they join (each with a bot
 * partner) unless they sit with a friend (sit). Twelve warriors are offered.
 * Each round the pairs meet in a round robin (src/engine/duo.js
 * teamMeetings); the home pair chooses the matchup (setFace), and each run
 * is served, for the round, the choice and the builds of the players in
 * its pair's meeting who were ready: duo.js works out the two duels from
 * them, the same for all four runs.
 */
import { CHAMPION_RULES } from '../src/data/champions.js';
import { DUO_RULES, PINGS } from '../src/data/duo.js';
import { WARRIOR_IDS } from '../src/data/warriors.js';
import { mateOf, teamMeetings, teamOf } from '../src/engine/duo.js';
import { rivalFights } from '../src/engine/lobby.js';
import { createRng } from '../src/engine/rng.js';

export const SEATS = ['s1', 's2', 's3', 's4', 's5', 's6'];
/** A Duo lobby's seats, and its pairs. */
export const DUO_SEATS = ['s1', 's2', 's3', 's4', 's5', 's6', 's7', 's8'];
export const DUO_TEAMS = [['s1', 's2'], ['s3', 's4'], ['s5', 's6'], ['s7', 's8']];
/** Where players sit as they join a Duo lobby: one to a pair first. */
const DUO_FILL = ['s1', 's3', 's5', 's7', 's2', 's4', 's6', 's8'];
/** A lobby's seats. */
export const seatsOf = (lobby) => (lobby.duo ? DUO_SEATS : SEATS);
export const LOBBY_RULES = {
  /** Warriors a lobby's draft offers. */
  offered: 10,
  /** Warriors a Duo lobby's draft offers. */
  duoOffered: 12,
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
 * The lobby a seat's run starts with in a Duo lobby (duo.js
 * createLobbyRun): seats as they are, with the players' names.
 */
export function duoLobbyFor(lobby, seat) {
  const names = {};
  for (const [s, p] of Object.entries(lobby.seats)) names[s] = p.name;
  return { seat, order: [...lobby.order], teams: DUO_TEAMS.map((t) => [...t]), picks: { ...lobby.picks }, names, ...(lobby.relay ? { relay: true } : {}) };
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
  function create(player, { quick = false, stamp, seed, duo = false, relay = false }) {
    forget();
    const code = newCode();
    const lobby = {
      code, stamp, seed, quick, duo: !!duo, relay: !!duo && !!relay, host: player.id, status: 'open', created: now(), touched: now(), startAt: null,
      // seat → { id, name, runId, state } for players; bots have none.
      seats: {}, joinOrder: [], order: null, offered: null, prefs: null, picks: {}, turn: 0, pickBy: null,
      round: 0, deadline: null,
    };
    lobbies.set(code, lobby);
    join(lobby, player);
    return lobby;
  }

  /** An open quick match to join, if any, with these rules (a Duo one if duo, a relay if relay). */
  function openQuick(stamp, playerId, duo = false, relay = false) {
    forget();
    for (const l of lobbies.values()) {
      if (l.quick && l.status === 'open' && l.stamp === stamp && !!l.duo === !!duo && !!l.relay === (!!duo && !!relay) && l.joinOrder.length < seatsOf(l).length && !l.joinOrder.includes(playerId)) return l;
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
    if (lobby.joinOrder.length >= seatsOf(lobby).length) return 'That lobby is full.';
    const seat = lobby.duo ? DUO_FILL.find((x) => !lobby.seats[x]) : SEATS[lobby.joinOrder.length];
    lobby.seats[seat] = { id: player.id, name: player.name, runId: null, state: 'waiting' };
    lobby.joinOrder.push(player.id);
    lobby.touched = now();
    if (lobby.quick && lobby.joinOrder.length === 2) lobby.startAt = now() + LOBBY_RULES.quickStartMs;
    if (lobby.joinOrder.length === seatsOf(lobby).length) start(lobby);
    return null;
  }

  /** A Duo lobby, before the draft: a player moves to an empty seat (beside a friend). */
  function sit(lobby, playerId, seat) {
    const from = seatOf(lobby, playerId);
    if (!from) return 'You’re not in that lobby.';
    if (!lobby.duo) return 'Seats are only chosen in a Duo lobby.';
    if (lobby.status !== 'open') return 'The draft has started.';
    if (!DUO_SEATS.includes(seat)) return 'No such seat.';
    if (lobby.seats[seat]) return seat === from ? null : 'That seat is taken.';
    lobby.seats[seat] = lobby.seats[from];
    delete lobby.seats[from];
    lobby.touched = now();
    return null;
  }

  /**
   * A Duo lobby: the home pair's choice of matchup for the round being
   * played (duo.js lobbyDuels), by either of the pair; the last stands.
   */
  function setFace(lobby, playerId, round, face) {
    const seat = seatOf(lobby, playerId);
    if (!lobby.duo || lobby.status !== 'play') return 'No matchup to choose.';
    if (round !== lobby.round) return 'Bad round.';
    if (face !== 0 && face !== 1) return 'Bad matchup.';
    const team = teamOf(lobby, seat);
    // A relay lobby: each pair chooses who of it goes first (the index in
    // its team), every round, the other pair not told until it's served.
    if (lobby.relay) {
      lobby.leads ??= {};
      lobby.leads[round] = { ...lobby.leads[round], [team]: face };
      lobby.touched = now();
      return null;
    }
    const m = teamMeetings(lobby, round);
    if (!m || !m.home[team]) return 'The other pair chooses this round.';
    lobby.faces ??= {};
    lobby.faces[round] = { ...lobby.faces[round], [team]: face };
    lobby.touched = now();
    return null;
  }

  /**
   * A quick ping to your partner (data/duo.js PINGS), in a Duo lobby from
   * the waiting room on: kept on the pair, the last DUO_RULES.pings.kept,
   * one a seat every everyMs.
   */
  function ping(lobby, playerId, id) {
    const seat = seatOf(lobby, playerId);
    if (!seat) return { status: 404, error: 'You’re not in that lobby.' };
    if (!lobby.duo || lobby.status === 'done') return { status: 409, error: 'Pings are for partners in a Duo lobby.' };
    if (!PINGS.some((p) => p.id === id)) return { status: 400, error: 'No such ping.' };
    const team = DUO_TEAMS.findIndex((t) => t.includes(seat));
    lobby.pings ??= {};
    const list = (lobby.pings[team] ??= []);
    const last = list.findLast((p) => p.seat === seat);
    if (last && now() - last.at < DUO_RULES.pings.everyMs) return { status: 429, error: 'One ping at a time.' };
    list.push({ seat, id, at: now() });
    if (list.length > DUO_RULES.pings.kept) list.splice(0, list.length - DUO_RULES.pings.kept);
    lobby.touched = now();
    return null;
  }

  /** A Duo lobby's matchup in a round: the home pair's choice, 0 if none. */
  function faceFor(lobby, round, team) {
    const m = teamMeetings(lobby, round);
    if (!m) return 0;
    const home = m.home[team] ? team : m.pairs[team];
    return lobby.faces?.[round]?.[home] === 1 ? 1 : 0;
  }

  /** A relay Duo lobby's pair's lead in a round (the index in its team of who goes first), 0 if none. */
  function leadFor(lobby, round, team) {
    return lobby.leads?.[round]?.[team] === 1 ? 1 : 0;
  }

  /** Leaves: before the draft the seat empties; after it, a bot takes over. */
  function leave(lobby, playerId) {
    const seat = seatOf(lobby, playerId);
    if (!seat) return;
    lobby.touched = now();
    if (lobby.status === 'open') {
      // Seats close up, so players stay in s1, s2, … in join order. A Duo
      // lobby's players keep the seats they chose.
      if (lobby.duo) {
        delete lobby.seats[seat];
        lobby.joinOrder = lobby.joinOrder.filter((id) => id !== playerId);
      } else {
        const left = lobby.joinOrder.filter((id) => id !== playerId).map((id) => lobby.seats[seatOf(lobby, id)]);
        lobby.seats = {};
        left.forEach((p, i) => (lobby.seats[SEATS[i]] = p));
        lobby.joinOrder = left.map((p) => p.id);
      }
      const left = lobby.joinOrder;
      if (!left.length) lobbies.delete(lobby.code);
      else if (lobby.host === playerId) lobby.host = left[0];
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
    const seats = seatsOf(lobby);
    lobby.order = shuffled(rng, seats);
    const drawn = new Set(shuffled(rng, WARRIOR_IDS).slice(0, lobby.duo ? LOBBY_RULES.duoOffered : LOBBY_RULES.offered));
    lobby.offered = WARRIOR_IDS.filter((w) => drawn.has(w));
    lobby.prefs = Object.fromEntries(seats.map((s) => [s, shuffled(rng, lobby.offered)]));
    if (lobby.duo) lobby.teams = DUO_TEAMS.map((t) => [...t]);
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
      const players = seatsOf(lobby).filter((s) => active(lobby, s));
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
    const seats = seatsOf(lobby);
    const ready = seats.filter((s) => lobby.seats[s]?.state === 'ready');
    // Whoever wasn't ready in time leaves the lobby; their run plays on alone.
    for (const s of seats) if (lobby.seats[s]?.state === 'playing') lobby.seats[s].state = 'dropped';
    const serve = [];
    if (lobby.duo) {
      // Each ready run: the matchup, and the ready players' builds in its
      // pair's meeting (its partner's alone in a champion's round).
      const m = teamMeetings(lobby, round);
      for (const s of ready) {
        const team = teamOf(lobby, s);
        const others = [mateOf(lobby, s), ...(m ? lobby.teams[m.pairs[team]] : [])];
        const builds = {};
        for (const o of others) if (ready.includes(o)) builds[o] = lobby.seats[o].runId;
        // The partner's gift, if they were ready with one this round.
        const mate = mateOf(lobby, s);
        const g = ready.includes(mate) && lobby.seats[mate].gift?.round === round ? lobby.seats[mate].gift.gift : null;
        // A relay lobby: both pairs' leads (one pair's in a champion's round).
        const leads = lobby.relay ? Object.fromEntries([team, ...(m ? [m.pairs[team]] : [])].map((t) => [t, leadFor(lobby, round, t)])) : null;
        serve.push({ seat: s, runId: lobby.seats[s].runId, duo: { face: faceFor(lobby, round, team), builds, ...(g ? { gift: g } : {}), ...(leads ? { leads } : {}) } });
      }
    } else if (!isLoot(round)) {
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
    create, openQuick, get, join, leave, sit, setFace, ping, faceFor, leadFor, start, pick, advance, runOver, byRun, seatOf, active, available,
    setHooks: (h) => (hooks = h),
    size: () => lobbies.size,
  };
}
