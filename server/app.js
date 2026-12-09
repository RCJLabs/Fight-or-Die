/**
 * Fight or Die online: ghosts and the daily leaderboard (docs/MULTIPLAYER.md).
 *
 * The server never takes a client's word for a build or a result. A client
 * sends its run's seed, pick and action log, and the server replays the run
 * with the same engine (src/engine/verify.js). What the replay says is what
 * counts.
 *
 *   GET   /v1/health                 { ok, stamp }
 *   POST  /v1/players                { name } → { id, token, name }
 *   GET   /v1/players/me             → { id, name }
 *   PATCH /v1/players/me             { name } → { id, name }
 *   GET   /v1/players/me/ghosts      ?since=<id> → { fights, record }: how your ghosts did
 *   GET   /v1/runs/week              → { entries }: the week's best finished online runs
 *   POST  /v1/runs                   { stamp } → { id, seed }
 *   POST  /v1/runs/:id/ghost         { round, seat, warriorId, wins } → { ghost: { id, name, code } | null }
 *   POST  /v1/runs/:id/check         { warriorId, roster, log, ghosts } → { fights, wins, losses, status, crowned }
 *   POST  /v1/daily/:date            { stamp, warriorId, log } → { rank, entry }
 *   GET   /v1/daily/:date            → { date, entries, you }
 *   POST  /v1/stand/:date            { stamp, log } → { rank, players, entry }
 *   GET   /v1/stand/:date            → { date, entries, players, you }
 *
 * Live lobbies (server/lobbies.js); each answers with the lobby as you see it:
 *   POST  /v1/lobbies                { stamp, quick } → a new lobby, or an open quick match
 *                                     (duo: a Duo lobby of four pairs; relay: its meetings played as relays)
 *   GET   /v1/lobbies/:code
 *   POST  /v1/lobbies/:code/join     { stamp }
 *   POST  /v1/lobbies/:code/start    the host starts the draft
 *   POST  /v1/lobbies/:code/pick     { warriorId }
 *   POST  /v1/lobbies/:code/ready    { round, log, ghosts }: done shopping
 *   POST  /v1/lobbies/:code/leave
 *   POST  /v1/lobbies/:code/sit      { seat }: a Duo lobby, before the draft
 *   POST  /v1/lobbies/:code/face     { round, face }: a Duo lobby's home pair's matchup
 *                                     (a relay lobby: either pair's lead, the index in its team of who goes first)
 *   POST  /v1/lobbies/:code/ping     { ping }: a Duo lobby, a quick ping to your partner (data/duo.js PINGS)
 *   GET   /v1/lobbies/:code/fights/:round   the round's fights, with codes to watch
 *
 * Pick the winner (server/picks.js), a day's five matchups of real builds:
 *   GET   /v1/picks/:date          the matchups (and your calls and results, once made)
 *   POST  /v1/picks/:date          { calls: [{ w, how }] } → results, your rank and streak
 *   GET   /v1/picks/:date/board    the day's callers, best first
 *   GET   /v1/picks/alltime        every day's calls together, best first
 *
 * Players send `Authorization: Bearer <token>`. Errors are { error } with a
 * 4xx status; 409 with { error, stamp } means the client's game rules
 * differ from the server's (update one or the other).
 */
import { replayStand } from '../src/engine/laststand.js';
import { createHash, randomBytes, randomUUID } from 'node:crypto';
import { WARRIORS } from '../src/data/warriors.js';
import { arenaFor } from '../src/engine/arena.js';
import { simulateFight } from '../src/engine/combat.js';
import { decodeBuild, encodeBuild, encodeFight, rulesStamp } from '../src/engine/replay.js';
import { CHAMPION_RULES, CHAMPIONS } from '../src/data/champions.js';
import { CUSTOMS } from '../src/data/customs.js';
import { RULES, dailyMutator, mutatorId, toBuild } from '../src/engine/run.js';
import { replayRun } from '../src/engine/verify.js';
import { rivalFights } from '../src/engine/lobby.js';
import { DUO_TEAMS, createLobbies, duoLobbyFor, lobbyFor, pairings, seatsOf } from './lobbies.js';
import { teamMeetings } from '../src/engine/duo.js';
import { PICKS_RULES, badCalls, dealPicks, fightPick, scoreCalls, shownSide } from './picks.js';

export const LIMITS = {
  /** Largest request body, in bytes. */
  body: 512 * 1024,
  /** A save code's length. */
  save: 64 * 1024,
  /** Requests per address per minute. */
  perMinute: 240,
  /** Online runs a player may start per day. */
  runsPerDay: 200,
  /** Entries a leaderboard lists. */
  board: 100,
  /** Ghost fights a report lists. */
  ghostFights: 50,
  /** The latest round a ghost is asked for. */
  maxRound: 60,
  /** Challenges a player may send per day. */
  challengesPerDay: 30,
  /** Days a challenge stays open. */
  challengeDays: 30,
  /** Friends who may answer one challenge. */
  answersPerChallenge: 100,
  /** Challenges, and answers, a report lists. */
  challengeList: 50,
};

/** A challenge's id: six letters and digits, none mistaken for another. */
const CHALLENGE_ABC = '23456789ABCDEFGHJKMNPQRSTUVWXYZ';
const CHALLENGE_ID = /^[2-9A-HJKMNP-Z]{6}$/;

const NAME = /^[\p{L}\p{N} _'.-]{2,20}$/u;
const DATE = /^\d{4}-\d{2}-\d{2}$/;
const DAY_MS = 86400000;

class HttpError extends Error {
  constructor(status, message, extra = {}) {
    super(message);
    this.status = status;
    this.extra = extra;
  }
}

const hashToken = (token) => createHash('sha256').update(String(token)).digest('hex');

function cleanName(name) {
  const n = String(name ?? '').trim().replace(/\s+/g, ' ');
  if (!NAME.test(n)) throw new HttpError(400, 'A name is 2 to 20 letters, digits, spaces or - _ \' .');
  return n;
}

/** A date string's day number, UTC. */
const dayOf = (date) => Math.floor(Date.parse(`${date}T00:00:00Z`) / DAY_MS);

/** Your best crowned run as a ghost (selfGhost): a chance a round, in rounds from..to. */
const SELF_GHOST = { from: 4, to: 9, chance: 0.08 };
const MONTHS = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];

/**
 * @param {ReturnType<import('./store.js').openStore>} store
 * @param {{ now?: () => number, random?: () => number }} [opts] clock and
 *   randomness, for tests
 */
export function createApp(store, opts = {}) {
  const now = opts.now ?? Date.now;
  const random = opts.random ?? Math.random;
  const stamp = rulesStamp();
  const hits = new Map();
  const lobbies = createLobbies({ now, random });
  lobbies.setHooks({ onDraft: startLobbyRuns, onRound: serveLobbyRound });

  function limited(addr) {
    const minute = Math.floor(now() / 60000);
    const h = hits.get(addr);
    if (!h || h.minute !== minute) {
      if (hits.size > 10000) hits.clear();
      hits.set(addr, { minute, n: 1 });
      return false;
    }
    return ++h.n > LIMITS.perMinute;
  }

  function auth(req) {
    const m = /^Bearer (\S+)$/.exec(req.headers.authorization ?? '');
    const player = m ? store.playerByToken(hashToken(m[1])) : null;
    if (!player) throw new HttpError(401, 'Unknown player. Register again from Online in the game.');
    return player;
  }

  function sameRules(claimed) {
    if (claimed !== stamp) throw new HttpError(409, 'Your game and the server have different rules. Update the game.', { stamp });
  }

  function ownRun(player, id) {
    const run = store.run(id);
    if (!run || run.player_id !== player.id) throw new HttpError(404, 'No such run.');
    if (run.stamp !== stamp) throw new HttpError(409, 'The rules changed since this run began, so it plays on offline.', { stamp });
    return run;
  }

  // ── Routes ──

  function health() {
    return { ok: true, stamp };
  }

  function register(body) {
    const name = cleanName(body.name);
    const token = randomBytes(24).toString('base64url');
    const id = randomUUID();
    store.addPlayer({ id, tokenHash: hashToken(token), name, created: now() });
    return { id, token, name };
  }

  function me(req) {
    const player = auth(req);
    return { id: player.id, name: player.name };
  }

  /** How your ghosts did against other players, newest first: fights after `since` (an id). */
  function ghostNews(req, url) {
    const player = auth(req);
    const since = Math.max(0, Number(url.searchParams.get('since')) || 0);
    const fights = store.ghostFights(player.id, since, LIMITS.ghostFights).map((g) => ({
      id: g.id, round: g.round, warriorId: g.ghost_warrior, outcome: g.outcome, opponent: g.challenger_name,
      opponentWarriorId: g.challenger_warrior, code: g.code, created: g.created,
    }));
    const rec = store.ghostRecord(player.id);
    return { fights, record: { wins: rec.win ?? 0, losses: rec.loss ?? 0, draws: rec.draw ?? 0 } };
  }

  // ── Friend challenges ──
  // A player sends their build as a challenge, by a short id; a friend
  // answers it with a build of their own, and the server plays the fight.
  // The friend sees the challenge's warrior and gear, not its tactics or
  // code, and only their first answer counts, so they can't try builds
  // against it until one wins. The fight's code comes back to both. The
  // sender may name a duel custom (src/data/customs.js) to fight it by.

  function openChallenge(id) {
    const c = CHALLENGE_ID.test(String(id)) ? store.challenge(String(id)) : null;
    if (!c) throw new HttpError(404, 'No challenge has that code. Check it with your friend.');
    if (c.created < now() - LIMITS.challengeDays * DAY_MS) throw new HttpError(410, 'That challenge has closed: they stay open for 30 days.');
    return c;
  }

  /** A build code from this version of the game, decoded. */
  function buildOf(code, mine) {
    const d = decodeBuild(code);
    if (!d.ok) throw new HttpError(400, d.error);
    if (!d.sameRules) {
      throw new HttpError(409, mine ? 'Your build code is from another version of the game. Update the game, or use a build from this version.'
        : 'That challenge is from another version of the game: ask your friend for a new one.', { stamp });
    }
    return d.entry;
  }

  function newChallenge(req, body) {
    const player = auth(req);
    const entry = buildOf(body.build, true);
    const custom = body.custom ?? null;
    if (custom !== null && !(typeof custom === 'string' && Object.hasOwn(CUSTOMS, custom))) throw new HttpError(400, 'Unknown duel custom.');
    if (store.challengesSince(player.id, now() - DAY_MS) >= LIMITS.challengesPerDay) {
      throw new HttpError(429, `That's ${LIMITS.challengesPerDay} challenges today. Send more tomorrow.`);
    }
    // The name the challenge goes by is the player's, whatever the code says.
    const code = encodeBuild({ build: entry.build, name: `${player.name}’s ${WARRIORS[entry.build.warriorId].name}`, round: entry.round });
    for (let tries = 0; ; tries++) {
      const id = Array.from(randomBytes(6), (b) => CHALLENGE_ABC[b % CHALLENGE_ABC.length]).join('');
      try {
        store.addChallenge({ id, ownerId: player.id, warriorId: entry.build.warriorId, round: entry.round, code, custom, created: now() });
        return { id, warriorId: entry.build.warriorId, round: entry.round, custom };
      } catch (e) {
        if (tries >= 5) throw e;
      }
    }
  }

  /** What a friend sees before answering: whose, the warrior and its gear. */
  function challengeView(req, id) {
    const c = openChallenge(id);
    const d = decodeBuild(c.code);
    let you = null;
    if (req.headers.authorization) you = auth(req);
    const answered = you ? store.answer(c.id, you.id) : null;
    return {
      id: c.id, from: c.owner_name, warriorId: c.warrior_id, round: c.round, created: c.created, custom: c.custom ?? null,
      gear: d.ok ? Object.values(d.entry.build.loadout).filter(Boolean).map((it) => it.id) : [],
      sameRules: d.ok && d.sameRules, yours: you?.id === c.owner_id,
      answered: answered ? { outcome: { win: 'loss', loss: 'win' }[answered.outcome] ?? 'draw', code: answered.code } : null,
    };
  }

  /** A friend's answer: the fight, played here, from the friend's side. */
  function answerChallenge(req, id, body) {
    const player = auth(req);
    const c = openChallenge(id);
    if (c.owner_id === player.id) throw new HttpError(400, 'That’s your own challenge: send it to a friend.');
    const before = store.answer(c.id, player.id);
    if (before) return { outcome: { win: 'loss', loss: 'win' }[before.outcome] ?? 'draw', code: before.code, counted: false };
    if (store.answerCount(c.id) >= LIMITS.answersPerChallenge) throw new HttpError(429, 'That challenge has all the answers it can take.');
    const theirs = buildOf(c.code, false);
    const mine = buildOf(body.build, true);
    // You're side a, as in a ghost fight; the seed is the challenge's and yours.
    const seed = `challenge:${c.id}:${player.id}`;
    const names = { a: `${player.name}’s ${WARRIORS[mine.build.warriorId].name}`, b: theirs.name ?? `${c.owner_name}’s ${WARRIORS[c.warrior_id].name}` };
    const arena = arenaFor(seed, 2);
    // By the custom the challenge names, if one; a custom since dropped from
    // the game is fought without (the rules stamp would have changed anyway).
    const custom = c.custom && Object.hasOwn(CUSTOMS, c.custom) ? c.custom : null;
    const result = simulateFight(mine.build, theirs.build, seed, { names, arena, ...(custom ? { custom } : {}) });
    const outcome = result.winner === 'a' ? 'win' : result.winner === 'b' ? 'loss' : 'draw';
    const round = Math.max(mine.round ?? 0, theirs.round ?? 0) || null;
    const code = encodeFight({ a: mine.build, b: theirs.build, seed, arena, names, round, ...(custom ? { custom } : {}) });
    store.addAnswer({ challengeId: c.id, ownerId: c.owner_id, challengerId: player.id, challengerName: player.name,
      challengerWarrior: mine.build.warriorId, outcome: { win: 'loss', loss: 'win' }[outcome] ?? 'draw', code, created: now() });
    return { outcome, code, counted: true };
  }

  /** Your challenges, and the answers to them, newest first, for your news. */
  function challengeNews(req) {
    const player = auth(req);
    const challenges = store.challengesOf(player.id, LIMITS.challengeList).map((c) => ({
      id: c.id, warriorId: c.warrior_id, round: c.round, created: c.created, custom: c.custom ?? null,
      open: c.created >= now() - LIMITS.challengeDays * DAY_MS,
      answers: c.answers, wins: c.wins ?? 0, losses: c.losses ?? 0,
    }));
    const answers = store.answersFor(player.id, LIMITS.challengeList).map((a) => ({
      id: a.id, challengeId: a.challenge_id, outcome: a.outcome, opponent: a.challenger_name,
      opponentWarriorId: a.challenger_warrior, code: a.code, created: a.created,
    }));
    return { challenges, answers };
  }

  /** The week's best finished online runs: the crown, then wins, then fewer losses. */
  function week(req) {
    let player = null;
    if (req.headers.authorization) player = auth(req);
    const rows = store.week(stamp, now() - 7 * DAY_MS, LIMITS.board);
    return { entries: rows.map((r, i) => ({ rank: i + 1, name: r.name, warriorId: r.warrior_id, wins: r.wins, losses: r.losses,
      crowned: !!r.crowned, you: player ? r.player_id === player.id : false })) };
  }

  /**
   * Your save, shared by every device you play on (the profile, records and
   * daily days, as the game's save code). The server only keeps it: the
   * game merges it with its own before sending it back (docs/MULTIPLAYER.md).
   */
  function getSave(req) {
    const player = auth(req);
    const s = store.save(player.id);
    return s ? { save: s.data, updated: s.updated } : { save: null, updated: 0 };
  }

  function putSave(req, body) {
    const player = auth(req);
    const save = body.save;
    if (typeof save !== 'string' || !save.length || save.length > LIMITS.save) throw new HttpError(400, 'Bad save.');
    const t = now();
    store.putSave(player.id, save, t);
    return { ok: true, updated: t };
  }

  function rename(req, body) {
    const player = auth(req);
    const name = cleanName(body.name);
    store.rename(player.id, name);
    return { id: player.id, name };
  }

  function startRun(req, body) {
    const player = auth(req);
    sameRules(body.stamp);
    if (store.runsSince(player.id, now() - DAY_MS) >= LIMITS.runsPerDay) throw new HttpError(429, 'That’s a lot of runs today. Play this one offline.');
    const id = randomUUID();
    const seed = `online:${randomBytes(9).toString('base64url')}`;
    store.addRun({ id, playerId: player.id, seed, stamp, created: now() });
    return { id, seed };
  }

  /**
   * A ghost for a round: another player's build from the same round with
   * about the same record. The same round asked again gets the same ghost.
   * Preferred: the run this seat met before (a rival who grows), then the
   * drafted rival's warrior, then the same number of wins; a run already
   * met in another seat last.
   */
  function ghost(req, id, body) {
    const player = auth(req);
    const run = ownRun(player, id);
    const round = Number(body.round);
    if (!Number.isInteger(round) || round < 1 || round > LIMITS.maxRound) throw new HttpError(400, 'Bad round.');
    const asText = (s) => (s.player_id === player.id ? { id: s.id, name: selfName(s), code: s.code, self: true } : { id: s.id, name: s.name, code: s.code });
    const had = store.served(run.id, round);
    if (had) return { ghost: asText(store.snapshot(had.snapshot_id)) };
    if (inLiveLobby(run)) throw new HttpError(400, 'This run’s opponents come from its lobby.');
    if (round <= run.fights) throw new HttpError(400, 'That round has been fought.');
    const own = selfGhost(player, run, round, body);
    if (own) {
      store.serve(run.id, round, own.id, typeof body.seat === 'string' ? body.seat.slice(0, 8) : null);
      return { ghost: asText(own) };
    }
    const wins = Math.max(0, Number(body.wins) || 0);
    const key = poolKey(body.mutator);
    let pool = store.pool(key, round, player.id, wins - 1, wins + 1);
    if (!pool.length) pool = store.pool(key, round, player.id, 0, 1000);
    if (!pool.length) return { ghost: null };
    const before = store.servedFor(run.id);
    const seatRun = before.filter((s) => s.seat === body.seat && body.seat).map((s) => s.run_id);
    const otherRuns = new Set(before.filter((s) => s.seat !== body.seat).map((s) => s.run_id));
    const score = (s) =>
      (seatRun.includes(s.run_id) ? 8 : 0) + (s.warrior_id === body.warriorId ? 4 : 0) + (s.wins === wins ? 1 : 0) - (otherRuns.has(s.run_id) ? 16 : 0);
    const best = Math.max(...pool.map(score));
    const top = pool.filter((s) => score(s) === best);
    const pick = top[Math.floor(random() * top.length)];
    store.serve(run.id, round, pick.id, typeof body.seat === 'string' ? body.seat.slice(0, 8) : null);
    return { ghost: asText(pick) };
  }

  /**
   * Your best run, back: now and then (SELF_GHOST.chance a round, rounds
   * from..to but a champion's, once a run) the ghost is your own best crowned run as it was
   * in this round, "Your Knight of 12 March". Any rules version's, as long
   * as its build still decodes; none with a mutator, either side.
   */
  function selfGhost(player, run, round, body) {
    if (round < SELF_GHOST.from || round > SELF_GHOST.to || mutatorId(body.mutator ?? null)) return null;
    // Not in a champion's round, where it would never be met.
    if (CHAMPION_RULES.lootRounds.includes(round) || Number(body.wins) >= RULES.winsToFinish) return null;
    if (store.servedFor(run.id).some((s) => s.player_id === player.id)) return null;
    if (random() >= SELF_GHOST.chance) return null;
    for (const best of store.bestCrowned(player.id)) {
      if (best.id === run.id) continue;
      const s = store.snapshot(`${best.id}:${round}`);
      if (s && !s.stamp.includes(':') && decodeBuild(s.code).ok) return s;
    }
    return null;
  }

  /** "Your Knight of 12 March": the warrior, and the day their run began. */
  function selfName(s) {
    const d = new Date(store.run(s.run_id)?.created ?? s.created);
    return `Your ${WARRIORS[s.warrior_id]?.name ?? 'warrior'} of ${d.getUTCDate()} ${MONTHS[d.getUTCMonth()]}`;
  }

  /**
   * Ghosts are kept by rules: a run with a mutator (src/data/mutators.js)
   * meets, and leaves, ghosts from runs with the same one.
   */
  function poolKey(mutator) {
    const m = mutatorId(mutator ?? null);
    return m ? `${stamp}:${m}` : stamp;
  }

  /**
   * Replays the run so far. Each round fought becomes a ghost others can
   * meet. A round once checked can't change, and every ghost served for a
   * round that was fought must be the one in the claim.
   */
  function check(req, id, body) {
    const player = auth(req);
    const run = ownRun(player, id);
    const lobby = inLiveLobby(run);
    const out = checkClaim(player, run, body, (r) => {
      // A live run can't fight a round its lobby hasn't paired yet.
      if (lobby && r.fights.some((f) => f.round >= lobby.round)) throw new HttpError(400, 'Wait for your lobby to pair this round.');
    }).out;
    if (lobby && out.status !== 'shopping') lobbies.runOver(lobby, player.id);
    return out;
  }

  /** The lobby a run still plays in, or null. */
  function inLiveLobby(run) {
    if (!run.live) return null;
    const lobby = lobbies.get(run.live.code);
    if (!lobby || lobby.status !== 'play') return null;
    const seat = lobbies.seatOf(lobby, run.player_id);
    return seat && lobby.seats[seat].runId === run.id && lobbies.active(lobby, seat) ? lobby : null;
  }

  /** check, for a check and a lobby's ready: { r, out }. before(r) may refuse the replay. */
  function checkClaim(player, run, body, before = () => {}) {
    if (!run.good) throw new HttpError(422, 'This run failed a check before, so it plays on offline.');
    const ghosts = body.ghosts ?? {};
    if (typeof ghosts !== 'object' || Array.isArray(ghosts)) throw new HttpError(400, 'Bad ghosts.');
    const spoil = (why) => {
      store.spoilRun(run.id, now());
      return new HttpError(422, why);
    };
    const served = store.servedFor(run.id);
    // (A Duo lobby's run is replayed with the server's own record of it.)
    if (!run.live?.duo) for (const [round, g] of Object.entries(ghosts)) {
      const s = served.find((x) => String(x.round) === round);
      if (!s || g?.id !== s.id || g?.code !== s.code || (g?.side ?? null) !== (s.side ?? null)) {
        throw spoil(`Round ${round}’s ghost isn’t one the server gave.`);
      }
    }
    // A Duo lobby's run is replayed with what the server served it, whatever
    // the claim says: its rounds depend on others' builds.
    const claim = run.live?.duo
      ? { seed: run.seed, warriorId: run.live.warriorId, duo: run.live.duo, log: body.log, ghosts: duoGhosts(run.id) }
      : run.live
      ? { seed: run.seed, warriorId: run.live.warriorId, lobby: run.live.lobby, log: body.log, ghosts }
      : { seed: run.seed, unlocked: body.roster ?? null, warriorId: body.warriorId, heroic: body.heroic ?? 0, mutator: body.mutator ?? null, nemesis: body.nemesis ?? null, kit: body.kit ?? null, log: body.log, ghosts };
    const r = replayRun(claim);
    if (!r.ok) throw spoil(`The run doesn’t replay: ${r.error}`);
    before(r);
    for (const s of served) {
      const fought = r.fights.find((f) => f.round === s.round);
      if (fought && !fought.champion && !fought.nemesis && fought.ghost !== s.id) throw spoil(`Round ${s.round} didn’t meet its ghost.`);
    }
    const key = poolKey(r.run.mutator);
    for (const f of r.fights) pin(player, run, f.round, f.build, f.wins, f.losses, spoil, key);
    if (run.live) recordLobbyFights(player, run, r, served);
    // Fights against ghosts, for their owners' news, with a code to watch.
    // Not a lobby's: both players were there.
    for (const f of r.fights) {
      if (!f.ghost || served.find((x) => x.round === f.round)?.side) continue;
      const snap = store.snapshot(f.ghost);
      // Your own best run come back: no news to yourself.
      if (snap?.player_id === player.id) continue;
      const theirs = snap && decodeBuild(snap.code);
      if (!theirs?.ok) continue;
      const seed = `${run.seed}:fight:${f.round}`;
      const names = { a: `${player.name}’s ${WARRIORS[f.build.warriorId].name}`, b: `${snap.name}’s ${WARRIORS[snap.warrior_id].name}` };
      const code = encodeFight({ a: f.build, b: theirs.entry.build, seed, arena: arenaFor(run.seed, f.round, r.run.mutator ?? null), names, round: f.round });
      const outcome = { win: 'loss', loss: 'win' }[f.outcome] ?? 'draw';
      store.addGhostFight({ runId: run.id, round: f.round, snapshotId: snap.id, ownerId: snap.player_id, challengerId: player.id,
        challengerName: player.name, challengerWarrior: f.build.warriorId, ghostWarrior: snap.warrior_id, outcome, code, created: now() });
    }
    // A claim that arrives after a longer one (checks crossing on the way)
    // agrees with it, since checked rounds are pinned: the longer one stands.
    if (r.fights.length < run.fights) {
      return { r, out: { fights: run.fights, wins: run.wins, losses: run.losses, status: run.status, crowned: !!run.crowned } };
    }
    const out = { fights: r.fights.length, wins: r.run.wins, losses: r.run.losses, status: r.run.status, crowned: !!r.run.crowned };
    store.updateRun(run.id, { updated: now(), warriorId: r.run.warriorId, ...out });
    return { r, out };
  }

  /** A Duo lobby run's rounds as served: { round: { face, builds: { seat: { id, name, code } } } }. */
  function duoGhosts(runId) {
    const out = {};
    for (const [round, d] of Object.entries(store.duoServed(runId))) {
      const builds = {};
      for (const [seat, id] of Object.entries(d.builds)) {
        const snap = store.snapshot(id);
        if (snap) builds[seat] = { id: snap.id, name: snap.name, code: snap.code };
      }
      out[round] = { face: d.face, builds, ...(d.gift ? { gift: d.gift } : {}), ...(d.leads ? { leads: d.leads } : {}) };
    }
    return out;
  }

  /** A round's build becomes the run's ghost for it; once there, it can't change. */
  function pin(player, run, round, build, wins, losses, spoil, key = stamp) {
    const snapId = `${run.id}:${round}`;
    const had = store.snapshot(snapId);
    if (had && had.code !== encodeBuild({ build, name: had.name, round })) throw spoil(`Round ${round} was fought with another build before.`);
    if (!had) {
      store.addSnapshot({ id: snapId, runId: run.id, playerId: player.id, stamp: key, round, wins, losses,
        warriorId: build.warriorId, name: player.name, code: encodeBuild({ build, name: player.name, round }), created: now() });
    }
  }

  // ── Live lobbies ──

  /**
   * A live run's fights, kept on its lobby (in memory, as lobbies are) for
   * the players watching it: one entry a seat a round, with a fight code.
   * Two players who met both record their fight; the view keeps side a's.
   */
  function recordLobbyFights(player, run, r, served) {
    const lobby = lobbies.get(run.live.code);
    if (!lobby?.order) return;
    const seat = lobbies.seatOf(lobby, run.player_id);
    if (!seat || lobby.seats[seat].runId !== run.id) return;
    lobby.fightLog ??= {};
    const name = (b) => WARRIORS[b.warriorId].name;
    for (const f of r.fights) {
      const key = `${f.round}:${seat}`;
      if (lobby.fightLog[key]) continue;
      const s = served.find((x) => x.round === f.round);
      const loot = CHAMPION_RULES.lootRounds.includes(f.round);
      const against = f.champion || loot ? null : lobby.duo ? f.against : (s?.seat ?? pairings(lobby.order, rivalFights(f.round) % (lobby.order.length - 1))[seat]);
      const mine = `${player.name}’s ${name(f.build)}`;
      const named = lobby.duo ? (against && f.ghost ? lobby.seats[against]?.name : null) : s?.name;
      const theirs = f.champion ? CHAMPIONS[f.champion].name : named ? `${named}’s ${name(f.foe)}` : `Rival ${name(f.foe)}`;
      // A relay your partner held without you: no duel of yours to watch.
      if (lobby.duo && !f.duel) continue;
      const b = f.side === 'b';
      // A Duo lobby's duel as fought (verify.js: its seed, your build with
      // team synergies and any wounds carried); a solo lobby's, the round's.
      const mineBuild = f.fought ?? f.build;
      const code = encodeFight({ a: b ? f.foe : mineBuild, b: b ? mineBuild : f.foe, seed: f.seed ?? `${run.seed}:fight:${f.round}`, arena: arenaFor(run.seed, f.round, null),
        names: b ? { a: theirs, b: mine } : { a: mine, b: theirs }, round: f.round });
      lobby.fightLog[key] = { round: f.round, seat, against, champion: f.champion ?? null, side: f.side ?? 'a', outcome: lobby.duo ? f.duel : f.outcome, method: f.method ?? null,
        names: b ? { a: theirs, b: mine } : { a: mine, b: theirs }, code };
    }
  }

  /** The seats' labels as one seat sees them: 'you', then r1–r5 in draft order. */
  function labelsFor(lobby, you) {
    const label = {};
    let r = 0;
    if (lobby.order) for (const s of lobby.order) label[s] = s === you ? 'you' : `r${++r}`;
    return label;
  }

  /**
   * The lobby's fights (recordLobbyFights), one each, from side a: { round,
   * a, b (seat labels; b null for a champion), names, outcome (a's), method,
   * code? }, by round. withCodes: only that round's, with their codes.
   */
  function lobbyFights(lobby, you, withCodes = null) {
    const label = labelsFor(lobby, you);
    const log = lobby.fightLog ?? {};
    const out = [];
    for (const f of Object.values(log)) {
      if (withCodes != null && f.round !== withCodes) continue;
      // A fight two players both recorded: side a's stands for both.
      if (f.side === 'b' && f.against && log[`${f.round}:${f.against}`]?.side === 'a') continue;
      const flip = f.side === 'b';
      const outcome = flip ? ({ win: 'loss', loss: 'win' }[f.outcome] ?? 'draw') : f.outcome;
      const a = flip ? f.against : f.seat;
      const b = flip ? f.seat : f.against;
      const e = { round: f.round, a: a ? (label[a] ?? null) : null, b: b ? (label[b] ?? null) : null, champion: f.champion, names: f.names, outcome, method: f.method };
      if (withCodes != null) e.code = f.code;
      out.push(e);
    }
    const at = (x) => (x == null ? 9 : x === 'you' ? 0 : Number(x.slice(1)));
    return out.sort((x, y) => x.round - y.round || at(x.a) - at(y.a));
  }

  /** The draft is done: each player's run starts, on the lobby's seed. */
  function startLobbyRuns(lobby) {
    for (const seat of seatsOf(lobby)) {
      const p = lobby.seats[seat];
      if (!p || p.state !== 'playing') continue;
      p.runId = randomUUID();
      const live = lobby.duo ? { code: lobby.code, warriorId: lobby.picks[seat], duo: duoLobbyFor(lobby, seat) }
        : { code: lobby.code, warriorId: lobby.picks[seat], lobby: lobbyFor(lobby, seat) };
      store.addRun({ id: p.runId, playerId: p.id, seed: lobby.seed, stamp, created: now(), live });
    }
  }

  /** A round is paired: each player meets the other's build for it, pinned when they said ready. */
  function serveLobbyRound(lobby, round, serve) {
    for (const s of serve) {
      if (s.duo) {
        // The builds pinned when each said ready.
        const builds = {};
        for (const [seat, runId] of Object.entries(s.duo.builds)) if (store.snapshot(`${runId}:${round}`)) builds[seat] = `${runId}:${round}`;
        store.duoServe(s.runId, round, s.duo.face, builds, s.duo.gift ?? null, s.duo.leads ?? null);
        continue;
      }
      const snapId = `${s.theirRunId}:${round}`;
      if (store.snapshot(snapId)) store.serve(s.runId, round, snapId, s.against, s.side);
    }
  }

  /**
   * The round being played's fights between the others, known before it's
   * paired (the round robin), for calls while you wait: [{ a, b (labels),
   * names }]. A player's fight, not two bots'; none on a loot round, and
   * none for a seat that's at the final.
   */
  function nextFights(lobby, you, seats) {
    if (lobby.duo || lobby.status !== 'play' || CHAMPION_RULES.lootRounds.includes(lobby.round) || !lobby.order) return [];
    const bySeat = Object.fromEntries(seats.map((x) => [x.seat, x]));
    const who = (seat) => {
      const x = bySeat[seat];
      const w = WARRIORS[x.warriorId]?.name ?? 'Rival';
      return x.name && lobbies.active(lobby, seat) ? `${x.name}’s ${w}` : `Rival ${w}`;
    };
    const pairs = pairings(lobby.order, rivalFights(lobby.round) % (lobby.order.length - 1));
    const out = [];
    for (const s of lobby.order) {
      const t = pairs[s];
      if (lobby.order.indexOf(s) > lobby.order.indexOf(t) || s === you || t === you) continue;
      if (!lobbies.active(lobby, s) && !lobbies.active(lobby, t)) continue;
      if (bySeat[s].wins >= RULES.winsToFinish || bySeat[t].wins >= RULES.winsToFinish) continue;
      out.push({ a: bySeat[s].label, b: bySeat[t].label, names: { a: who(s), b: who(t) } });
    }
    return out;
  }

  function lobbyView(lobby, player) {
    const you = lobbies.seatOf(lobby, player.id);
    const t = now();
    const label = {};
    if (lobby.order) {
      let r = 0;
      for (const s of lobby.order) label[s] = s === you ? 'you' : `r${++r}`;
    }
    const seats = seatsOf(lobby).map((seat) => {
      const p = lobby.seats[seat];
      const run = p?.runId ? store.run(p.runId) : null;
      return { seat, label: label[seat] ?? null, name: p?.name ?? null, state: p?.state ?? 'bot', you: seat === you,
        warriorId: lobby.picks[seat] ?? null, wins: run?.wins ?? 0, losses: run?.losses ?? 0, fights: run?.fights ?? 0 };
    });
    const me = you ? lobby.seats[you] : null;
    const view = { code: lobby.code, status: lobby.status, quick: lobby.quick, host: lobby.host === player.id, you, seats,
      players: lobby.joinOrder.length, startsIn: lobby.status === 'open' && lobby.startAt != null ? Math.max(0, lobby.startAt - t) : null };
    if (lobby.duo) {
      // A Duo lobby: its pairs, and in play, whom yours meets this round:
      // { team, home (yours chooses), face (the choice so far) }.
      view.duo = true;
      view.teams = DUO_TEAMS;
      // A relay lobby (duo.js lobbyRelay): your pair's lead so far.
      if (lobby.relay) view.relay = true;
      // Your pair's quick pings, oldest first: { seat, ping, you, name, at
      // (an id), ago (ms) }.
      const team = DUO_TEAMS.findIndex((tm) => tm.includes(you));
      view.pings = (lobby.pings?.[team] ?? []).map((p) => ({ seat: p.seat, ping: p.id, you: p.seat === you, name: lobby.seats[p.seat]?.name ?? null, at: p.at, ago: Math.max(0, t - p.at) }));
      if (lobby.status === 'play' && you) {
        const team = DUO_TEAMS.findIndex((tm) => tm.includes(you));
        const m = teamMeetings({ teams: DUO_TEAMS }, lobby.round);
        view.meeting = m ? { team: m.pairs[team], home: !!m.home[team], face: lobbies.faceFor(lobby, lobby.round, team) } : null;
        if (lobby.relay) view.lead = lobbies.leadFor(lobby, lobby.round, team);
      }
    }
    if (lobby.order) {
      view.draft = { order: lobby.order, offered: lobby.offered, picks: lobby.picks, turn: lobby.turn,
        left: lobby.status === 'draft' ? Math.max(0, lobby.pickBy - t) : 0 };
    }
    if (lobby.status === 'play' || lobby.status === 'done') {
      view.round = lobby.round;
      view.resolved = lobby.resolved ?? 0;
      view.left = lobby.status === 'play' ? Math.max(0, lobby.deadline - t) : 0;
      // The fights so far, for a player whose run is over to watch (no codes:
      // GET …/fights/:round has them).
      view.fights = lobbyFights(lobby, you);
      view.next = nextFights(lobby, you, seats);
    }
    if (me?.runId) {
      const run = store.run(me.runId);
      if (run.live.duo) {
        view.run = { id: run.id, seed: run.seed, warriorId: run.live.warriorId, duo: run.live.duo };
        view.ghosts = duoGhosts(run.id);
      } else {
        view.run = { id: run.id, seed: run.seed, warriorId: run.live.warriorId, lobby: run.live.lobby };
        view.ghosts = Object.fromEntries(store.servedFor(run.id).map((g) => [g.round, { id: g.id, name: g.name, code: g.code, side: g.side ?? undefined }]));
      }
    }
    return view;
  }

  function lobbyOf(player, code) {
    const lobby = lobbies.get(code);
    if (!lobby || !lobbies.seatOf(lobby, player.id)) throw new HttpError(404, 'No such lobby. Check the code.');
    lobbies.advance(lobby);
    return lobby;
  }

  function newLobby(req, body) {
    const player = auth(req);
    sameRules(body.stamp);
    const quick = !!body.quick;
    const duo = !!body.duo;
    const relay = duo && !!body.relay;
    let lobby = quick ? lobbies.openQuick(stamp, player.id, duo, relay) : null;
    if (lobby) lobbies.join(lobby, player);
    else lobby = lobbies.create(player, { quick, duo, relay, stamp, seed: `live:${randomBytes(9).toString('base64url')}` });
    lobbies.advance(lobby);
    return lobbyView(lobby, player);
  }

  function joinLobby(req, code, body) {
    const player = auth(req);
    sameRules(body.stamp);
    const lobby = lobbies.get(code);
    if (!lobby) throw new HttpError(404, 'No lobby has that code.');
    const err = lobbies.join(lobby, player);
    if (err) throw new HttpError(409, err);
    lobbies.advance(lobby);
    return lobbyView(lobby, player);
  }

  function lobbyAction(req, code, action, body) {
    const player = auth(req);
    const lobby = lobbyOf(player, code);
    if (action === 'start') {
      if (lobby.host !== player.id) throw new HttpError(403, 'Only the host starts the draft.');
      lobbies.start(lobby);
    } else if (action === 'pick') {
      const err = lobbies.pick(lobby, player.id, body.warriorId);
      if (err) throw new HttpError(409, err);
    } else if (action === 'leave') {
      lobbies.leave(lobby, player.id);
      return { left: true };
    } else if (action === 'ready') {
      ready(player, lobby, body);
    } else if (action === 'sit') {
      const err = lobbies.sit(lobby, player.id, String(body.seat ?? ''));
      if (err) throw new HttpError(409, err);
    } else if (action === 'face') {
      const err = lobbies.setFace(lobby, player.id, Number(body.round), Number(body.face));
      if (err) throw new HttpError(409, err);
    } else if (action === 'ping') {
      const err = lobbies.ping(lobby, player.id, String(body.ping ?? ''));
      if (err) throw new HttpError(err.status, err.error);
    }
    return lobbyView(lobby, player);
  }

  /** Done shopping: the run so far is checked, and its build for the round pinned. */
  function ready(player, lobby, body) {
    const seat = lobbies.seatOf(lobby, player.id);
    if (lobby.status !== 'play' || !lobbies.active(lobby, seat)) throw new HttpError(409, 'You’re not playing in this lobby any more.');
    const round = Number(body.round);
    if (round < lobby.round) return;
    if (round !== lobby.round) throw new HttpError(400, 'Bad round.');
    const run = store.run(lobby.seats[seat].runId);
    const { r } = checkClaim(player, run, body, (rr) => {
      if (rr.fights.length !== round - 1) throw new HttpError(400, `Your run has fought ${rr.fights.length} rounds, not ${round - 1}.`);
    });
    if (r.run.status !== 'shopping') {
      lobbies.runOver(lobby, player.id);
      return;
    }
    pin(player, run, round, toBuild(r.run), r.run.wins, r.run.losses, (why) => {
      store.spoilRun(run.id, now());
      return new HttpError(422, why);
    });
    lobby.seats[seat].state = 'ready';
    // A Duo partner's gift this round, as the checked run sent it: served to
    // the partner with the round (lobbies.js resolve).
    if (lobby.duo) lobby.seats[seat].gift = r.run.gifts?.[round] ? { round, gift: r.run.gifts[round] } : null;
    lobbies.advance(lobby);
  }

  function checkDate(date) {
    if (!DATE.test(date) || Number.isNaN(dayOf(date))) throw new HttpError(400, 'Bad date.');
    const today = Math.floor(now() / DAY_MS);
    // Players' local dates run from a day behind UTC to a day ahead; a
    // finished run may come in a day late.
    if (dayOf(date) < today - 2 || dayOf(date) > today + 1) throw new HttpError(400, 'That day’s challenge is closed.');
  }

  function board(date, player) {
    const rows = store.board(date);
    const entry = (d, i) => ({ rank: i + 1, name: d.name, warriorId: d.warrior_id, wins: d.wins, losses: d.losses, lives: d.lives,
      crowned: !!d.crowned, rounds: d.rounds, you: player ? d.player_id === player.id : false });
    const i = player ? rows.findIndex((d) => d.player_id === player.id) : -1;
    return { date, entries: rows.slice(0, LIMITS.board).map(entry), players: rows.length, you: i >= 0 ? entry(rows[i], i) : null };
  }

  function dailyResult(req, date, body) {
    const player = auth(req);
    checkDate(date);
    sameRules(body.stamp);
    if (store.daily(date, player.id)) throw new HttpError(409, 'You’ve sent that day’s result already.');
    const r = replayRun({ seed: `daily:${date}`, unlocked: null, warriorId: body.warriorId, mutator: dailyMutator(date), log: body.log });
    if (!r.ok) throw new HttpError(422, `The run doesn’t replay: ${r.error}`);
    if (r.run.status === 'shopping') throw new HttpError(422, 'The run isn’t over.');
    store.addDaily({ date, playerId: player.id, warriorId: r.run.warriorId, wins: r.run.wins, losses: r.run.losses,
      lives: r.run.lives, crowned: r.run.crowned, rounds: r.run.history.length, created: now() });
    const b = board(date, player);
    return { rank: b.you.rank, players: b.players, entry: b.you };
  }

  // ── Last stand ──

  /**
   * A finished Last stand (laststand.js), played back from its day and log:
   * the day's warrior, one a player a day. Ranked by foes held, then by
   * the fewest ticks it took.
   */
  function standResult(req, date, body) {
    const player = auth(req);
    checkDate(date);
    sameRules(body.stamp);
    if (store.stand(date, player.id)) throw new HttpError(409, 'You’ve sent that day’s stand already.');
    const r = replayStand({ date, log: body.log });
    if (!r.ok) throw new HttpError(422, `The stand doesn’t replay: ${r.error}`);
    if (r.stand.status !== 'over') throw new HttpError(422, 'The stand isn’t over.');
    const ticks = r.stand.history.reduce((n, h) => n + h.ticks, 0);
    store.addStand({ date, playerId: player.id, warriorId: r.stand.warriorId, beaten: r.stand.beaten, ticks, created: now() });
    const b = standBoard(date, player);
    return { rank: b.you.rank, players: b.players, entry: b.you };
  }

  function standBoard(date, player) {
    const rows = store.standBoard(date);
    const entry = (s, i) => ({ rank: i + 1, name: s.name, warriorId: s.warrior_id, beaten: s.beaten, ticks: s.ticks,
      you: player ? s.player_id === player.id : false });
    const i = player ? rows.findIndex((s) => s.player_id === player.id) : -1;
    return { date, entries: rows.slice(0, LIMITS.board).map(entry), players: rows.length, you: i >= 0 ? entry(rows[i], i) : null };
  }

  // ── Pick the winner ──

  /** A day's matchups, dealt from the ghost pool the first time they're asked for. */
  function picksDay(date) {
    let day = store.picksDay(date);
    if (!day) {
      const pool = store.picksPool(stamp, PICKS_RULES.minRound, now() - PICKS_RULES.poolDays * DAY_MS);
      // Fought once, when dealt: a rules change later doesn't change a day's results.
      const dealt = dealPicks(date, pool, random).map((m) => ({ ...m, result: fightPick(m) }));
      store.addPicksDay(date, stamp, dealt, now());
      day = store.picksDay(date);
    }
    return day.data;
  }

  /** The days in a row you've called, up to `date`. */
  function picksStreak(playerId, date) {
    const days = new Set(store.pickDates(playerId));
    let n = 0;
    for (let d = dayOf(date); days.has(new Date(d * DAY_MS).toISOString().slice(0, 10)); d--) n++;
    return n;
  }

  /** The day's callers: { players, top (10), you }. */
  function picksBoard(date, player) {
    const rows = store.picksBoard(date);
    const entry = (k, i) => ({ rank: i + 1, name: k.name, right: k.right, hows: k.hows, you: !!player && k.player_id === player.id });
    const mine = player ? rows.findIndex((k) => k.player_id === player.id) : -1;
    return { date, players: rows.length, top: rows.slice(0, 10).map(entry), you: mine >= 0 ? entry(rows[mine], mine) : null };
  }

  /** Every caller's days together: { players, top (10), you }. */
  function picksAllTime(player) {
    const rows = store.picksAllTime();
    const entry = (k, i) => ({ rank: i + 1, name: k.name, right: k.right, hows: k.hows, days: k.days, you: !!player && k.player_id === player.id });
    const mine = player ? rows.findIndex((k) => k.player_id === player.id) : -1;
    return { players: rows.length, top: rows.slice(0, 10).map(entry), you: mine >= 0 ? entry(rows[mine], mine) : null };
  }

  /** Your calls on a day and how they went, with the fights to watch. */
  function picksResult(date, player, mine) {
    const results = picksDay(date).map((m) => m.result);
    const scored = scoreCalls(mine.calls, results);
    return { calls: mine.calls, right: scored.right, hows: scored.hows, verdicts: scored.verdicts, results, streak: picksStreak(player.id, date),
      board: picksBoard(date, player) };
  }

  function picksView(req, date) {
    const player = auth(req);
    checkDate(date);
    const day = picksDay(date);
    const mine = store.pickOf(date, player.id);
    return { date, count: day.length, hows: PICKS_RULES.hows, matchups: day.map((m) => ({ a: shownSide(m.a), b: shownSide(m.b), arena: m.arena })),
      you: mine ? picksResult(date, player, mine) : null };
  }

  function callPicks(req, date, body) {
    const player = auth(req);
    checkDate(date);
    const err = badCalls(body.calls);
    if (err) throw new HttpError(400, err);
    const calls = body.calls.map((c) => ({ w: c.w, how: c.how || '' }));
    const results = picksDay(date).map((m) => m.result);
    const scored = scoreCalls(calls, results);
    if (!store.addPick({ date, playerId: player.id, calls, right: scored.right, hows: scored.hows, created: now() })) {
      throw new HttpError(409, 'You’ve called that day already.');
    }
    return picksResult(date, player, store.pickOf(date, player.id));
  }

  function dailyBoard(req, date) {
    if (!DATE.test(date)) throw new HttpError(400, 'Bad date.');
    let player = null;
    if (req.headers.authorization) player = auth(req);
    return board(date, player);
  }

  function route(req, body) {
    const url = new URL(req.url, 'http://x');
    const p = url.pathname.split('/').filter(Boolean);
    const m = req.method;
    if (p[0] !== 'v1') throw new HttpError(404, 'Not found.');
    if (m === 'GET' && p[1] === 'health' && p.length === 2) return health();
    if (p[1] === 'players') {
      if (m === 'POST' && p.length === 2) return register(body);
      if (m === 'GET' && p[2] === 'me' && p.length === 3) return me(req);
      if (m === 'GET' && p[2] === 'me' && p[3] === 'ghosts' && p.length === 4) return ghostNews(req, url);
      if (m === 'GET' && p[2] === 'me' && p[3] === 'challenges' && p.length === 4) return challengeNews(req);
      if (m === 'PATCH' && p[2] === 'me' && p.length === 3) return rename(req, body);
      if (p[2] === 'me' && p[3] === 'save' && p.length === 4) {
        if (m === 'GET') return getSave(req);
        if (m === 'POST') return putSave(req, body);
      }
    }
    if (p[1] === 'runs') {
      if (m === 'GET' && p[2] === 'week' && p.length === 3) return week(req);
      if (m === 'POST' && p.length === 2) return startRun(req, body);
      if (m === 'POST' && p.length === 4 && p[3] === 'ghost') return ghost(req, p[2], body);
      if (m === 'POST' && p.length === 4 && p[3] === 'check') return check(req, p[2], body);
    }
    if (p[1] === 'lobbies') {
      if (m === 'POST' && p.length === 2) return newLobby(req, body);
      if (m === 'GET' && p.length === 3) {
        const player = auth(req);
        return lobbyView(lobbyOf(player, p[2]), player);
      }
      if (m === 'GET' && p.length === 5 && p[3] === 'fights') {
        const player = auth(req);
        const lobby = lobbyOf(player, p[2]);
        const round = Number(p[4]);
        if (!Number.isInteger(round) || round < 1) throw new HttpError(400, 'Bad round.');
        return { round, fights: lobbyFights(lobby, lobbies.seatOf(lobby, player.id), round) };
      }
      if (m === 'POST' && p.length === 4 && p[3] === 'join') return joinLobby(req, p[2], body);
      if (m === 'POST' && p.length === 4 && ['start', 'pick', 'ready', 'leave', 'sit', 'face', 'ping'].includes(p[3])) return lobbyAction(req, p[2], p[3], body);
    }
    if (p[1] === 'challenges') {
      if (m === 'POST' && p.length === 2) return newChallenge(req, body);
      if (m === 'GET' && p.length === 3) return challengeView(req, p[2].toUpperCase());
      if (m === 'POST' && p.length === 4 && p[3] === 'answer') return answerChallenge(req, p[2].toUpperCase(), body);
    }
    if (p[1] === 'picks') {
      if (m === 'GET' && p.length === 3 && p[2] === 'alltime') return picksAllTime(req.headers.authorization ? auth(req) : null);
      if (m === 'GET' && p.length === 3) return picksView(req, p[2]);
      if (m === 'POST' && p.length === 3) return callPicks(req, p[2], body);
      if (m === 'GET' && p.length === 4 && p[3] === 'board') {
        if (!DATE.test(p[2])) throw new HttpError(400, 'Bad date.');
        return picksBoard(p[2], req.headers.authorization ? auth(req) : null);
      }
    }
    if (p[1] === 'daily' && p.length === 3) {
      if (m === 'POST') return dailyResult(req, p[2], body);
      if (m === 'GET') return dailyBoard(req, p[2]);
    }
    if (p[1] === 'stand' && p.length === 3) {
      if (m === 'POST') return standResult(req, p[2], body);
      if (m === 'GET') {
        if (!DATE.test(p[2])) throw new HttpError(400, 'Bad date.');
        return standBoard(p[2], req.headers.authorization ? auth(req) : null);
      }
    }
    throw new HttpError(404, 'Not found.');
  }

  /** The node:http request handler. */
  return function handle(req, res) {
    const send = (status, data) => {
      res.writeHead(status, {
        'content-type': 'application/json; charset=utf-8',
        'access-control-allow-origin': '*',
        'access-control-allow-headers': 'authorization, content-type',
        'access-control-allow-methods': 'GET, POST, PATCH, OPTIONS',
        'cache-control': 'no-store',
      });
      res.end(JSON.stringify(data));
    };
    if (req.method === 'OPTIONS') return send(204, {});
    if (limited(req.socket.remoteAddress ?? '?')) return send(429, { error: 'Too many requests. Wait a minute.' });
    const chunks = [];
    let size = 0;
    req.on('data', (c) => {
      size += c.length;
      if (size > LIMITS.body) {
        send(413, { error: 'Too much data.' });
        req.destroy();
      } else chunks.push(c);
    });
    req.on('end', () => {
      if (size > LIMITS.body) return;
      try {
        let body = {};
        if (chunks.length) {
          try {
            body = JSON.parse(Buffer.concat(chunks).toString('utf8'));
          } catch {
            throw new HttpError(400, 'Bad JSON.');
          }
          if (!body || typeof body !== 'object' || Array.isArray(body)) throw new HttpError(400, 'Bad JSON.');
        }
        send(200, route(req, body));
      } catch (e) {
        if (e instanceof HttpError) send(e.status, { error: e.message, ...e.extra });
        else {
          console.error(e);
          send(500, { error: 'The server tripped. Try again.' });
        }
      }
    });
  };
}
