/**
 * The server's storage: SQLite through Node's built-in node:sqlite (Node
 * 22.13 or later), so the server has no dependencies. ':memory:' for tests.
 *
 *   players    who plays online: a name, and a hash of their secret token
 *   runs       online runs: the seed the server issued, and how far the
 *              run has been checked (verify.js)
 *   snapshots  ghosts: the build each checked run took into each round
 *   served     the ghost each run was given for each round
 *   duo_served what each Duo lobby run was given for each round: the
 *              matchup, its meeting's players' builds (snapshot ids) and
 *              its partner's gift, if any
 *   daily      each player's checked result in each day's challenge
 *   stands     each player's checked Last stand on each day
 *   ghost_fights  each checked fight against a ghost, for its owner's news
 *   challenges    a build a player sent friends to beat, by a short id,
 *                 and the duel custom it is fought by, if any
 *   challenge_answers  each friend's answer: one a friend, judged here
 *   picks_days    Pick the winner: each day's matchups, dealt once (picks.js)
 *   picks         each player's calls on a day's matchups, scored
 *
 * A live lobby's run (server/lobbies.js) keeps its warrior and rivals in
 * runs.live, and the opponents it was served carry the side it fought as.
 */
import { DatabaseSync } from 'node:sqlite';

const SCHEMA = `
CREATE TABLE IF NOT EXISTS players (
  id TEXT PRIMARY KEY,
  token_hash TEXT NOT NULL UNIQUE,
  name TEXT NOT NULL,
  created INTEGER NOT NULL
);
CREATE TABLE IF NOT EXISTS saves (
  player_id TEXT PRIMARY KEY,
  data TEXT NOT NULL,
  updated INTEGER NOT NULL
);
CREATE TABLE IF NOT EXISTS runs (
  id TEXT PRIMARY KEY,
  player_id TEXT NOT NULL,
  seed TEXT NOT NULL,
  stamp TEXT NOT NULL,
  created INTEGER NOT NULL,
  updated INTEGER NOT NULL,
  warrior_id TEXT,
  fights INTEGER NOT NULL DEFAULT 0,
  wins INTEGER NOT NULL DEFAULT 0,
  losses INTEGER NOT NULL DEFAULT 0,
  status TEXT NOT NULL DEFAULT 'shopping',
  crowned INTEGER NOT NULL DEFAULT 0,
  -- 1 until a claim fails to replay; the run then leaves the ghost pool.
  good INTEGER NOT NULL DEFAULT 1
);
CREATE INDEX IF NOT EXISTS runs_player ON runs (player_id, created);
CREATE TABLE IF NOT EXISTS snapshots (
  id TEXT PRIMARY KEY,
  run_id TEXT NOT NULL,
  player_id TEXT NOT NULL,
  stamp TEXT NOT NULL,
  round INTEGER NOT NULL,
  wins INTEGER NOT NULL,
  losses INTEGER NOT NULL,
  warrior_id TEXT NOT NULL,
  name TEXT NOT NULL,
  code TEXT NOT NULL,
  created INTEGER NOT NULL,
  UNIQUE (run_id, round)
);
CREATE INDEX IF NOT EXISTS snapshots_pool ON snapshots (stamp, round, wins);
CREATE TABLE IF NOT EXISTS served (
  run_id TEXT NOT NULL,
  round INTEGER NOT NULL,
  snapshot_id TEXT NOT NULL,
  seat TEXT,
  PRIMARY KEY (run_id, round)
);
CREATE TABLE IF NOT EXISTS duo_served (
  run_id TEXT NOT NULL,
  round INTEGER NOT NULL,
  face INTEGER NOT NULL,
  builds TEXT NOT NULL,
  gift TEXT,
  leads TEXT,
  PRIMARY KEY (run_id, round)
);
CREATE TABLE IF NOT EXISTS ghost_fights (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  run_id TEXT NOT NULL,
  round INTEGER NOT NULL,
  snapshot_id TEXT NOT NULL,
  owner_id TEXT NOT NULL,
  challenger_id TEXT NOT NULL,
  challenger_name TEXT NOT NULL,
  challenger_warrior TEXT NOT NULL,
  ghost_warrior TEXT NOT NULL,
  -- From the ghost's side: win, loss or draw.
  outcome TEXT NOT NULL,
  code TEXT NOT NULL,
  created INTEGER NOT NULL,
  UNIQUE (run_id, round)
);
CREATE INDEX IF NOT EXISTS ghost_fights_owner ON ghost_fights (owner_id, id);
CREATE TABLE IF NOT EXISTS challenges (
  id TEXT PRIMARY KEY,
  owner_id TEXT NOT NULL,
  warrior_id TEXT NOT NULL,
  round INTEGER,
  code TEXT NOT NULL,
  created INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS challenges_owner ON challenges (owner_id, created);
CREATE TABLE IF NOT EXISTS challenge_answers (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  challenge_id TEXT NOT NULL,
  owner_id TEXT NOT NULL,
  challenger_id TEXT NOT NULL,
  challenger_name TEXT NOT NULL,
  challenger_warrior TEXT NOT NULL,
  -- From the challenge's side (its owner's): win, loss or draw.
  outcome TEXT NOT NULL,
  code TEXT NOT NULL,
  created INTEGER NOT NULL,
  UNIQUE (challenge_id, challenger_id)
);
CREATE INDEX IF NOT EXISTS challenge_answers_owner ON challenge_answers (owner_id, id);
CREATE TABLE IF NOT EXISTS daily (
  date TEXT NOT NULL,
  player_id TEXT NOT NULL,
  warrior_id TEXT NOT NULL,
  wins INTEGER NOT NULL,
  losses INTEGER NOT NULL,
  lives INTEGER NOT NULL,
  crowned INTEGER NOT NULL,
  rounds INTEGER NOT NULL,
  created INTEGER NOT NULL,
  PRIMARY KEY (date, player_id)
);
CREATE TABLE IF NOT EXISTS stands (
  date TEXT NOT NULL,
  player_id TEXT NOT NULL,
  warrior_id TEXT NOT NULL,
  beaten INTEGER NOT NULL,
  ticks INTEGER NOT NULL,
  created INTEGER NOT NULL,
  PRIMARY KEY (date, player_id)
);
CREATE TABLE IF NOT EXISTS picks_days (
  date TEXT PRIMARY KEY,
  stamp TEXT NOT NULL,
  data TEXT NOT NULL,
  created INTEGER NOT NULL
);
CREATE TABLE IF NOT EXISTS picks (
  date TEXT NOT NULL,
  player_id TEXT NOT NULL,
  calls TEXT NOT NULL,
  right INTEGER NOT NULL,
  hows INTEGER NOT NULL,
  created INTEGER NOT NULL,
  PRIMARY KEY (date, player_id)
);
CREATE INDEX IF NOT EXISTS picks_player ON picks (player_id, date);
`;

/** Plain objects, not SQLite's null-prototype rows. */
const plain = (row) => (row ? { ...row } : null);

export function openStore(path = ':memory:') {
  const db = new DatabaseSync(path);
  db.exec('PRAGMA journal_mode = WAL;');
  db.exec(SCHEMA);
  // Columns added since the first release.
  const cols = (t) => db.prepare(`PRAGMA table_info(${t})`).all().map((c) => c.name);
  if (!cols('runs').includes('live')) db.exec('ALTER TABLE runs ADD COLUMN live TEXT');
  if (!cols('served').includes('side')) db.exec('ALTER TABLE served ADD COLUMN side TEXT');
  if (!cols('challenges').includes('custom')) db.exec('ALTER TABLE challenges ADD COLUMN custom TEXT');
  if (!cols('duo_served').includes('gift')) db.exec('ALTER TABLE duo_served ADD COLUMN gift TEXT');
  if (!cols('duo_served').includes('leads')) db.exec('ALTER TABLE duo_served ADD COLUMN leads TEXT');
  const q = (sql) => db.prepare(sql);
  const st = {
    addPlayer: q('INSERT INTO players (id, token_hash, name, created) VALUES (?, ?, ?, ?)'),
    playerByToken: q('SELECT * FROM players WHERE token_hash = ?'),
    addGhostFight: q(`INSERT OR IGNORE INTO ghost_fights (run_id, round, snapshot_id, owner_id, challenger_id, challenger_name,
      challenger_warrior, ghost_warrior, outcome, code, created) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`),
    ghostFights: q('SELECT * FROM ghost_fights WHERE owner_id = ? AND id > ? ORDER BY id DESC LIMIT ?'),
    ghostRecord: q('SELECT outcome, COUNT(*) AS n FROM ghost_fights WHERE owner_id = ? GROUP BY outcome'),
    week: q(`SELECT r.*, p.name FROM runs r JOIN players p ON p.id = r.player_id
      WHERE r.stamp = ? AND r.good = 1 AND r.status != 'shopping' AND r.updated > ?
      ORDER BY r.crowned DESC, r.wins DESC, r.losses ASC, r.updated ASC LIMIT ?`),
    rename: q('UPDATE players SET name = ? WHERE id = ?'),
    addRun: q('INSERT INTO runs (id, player_id, seed, stamp, created, updated, live) VALUES (?, ?, ?, ?, ?, ?, ?)'),
    run: q('SELECT * FROM runs WHERE id = ?'),
    runsToday: q('SELECT COUNT(*) AS n FROM runs WHERE player_id = ? AND created > ?'),
    updateRun: q('UPDATE runs SET updated = ?, warrior_id = ?, fights = ?, wins = ?, losses = ?, status = ?, crowned = ? WHERE id = ?'),
    spoilRun: q('UPDATE runs SET good = 0, updated = ? WHERE id = ?'),
    addSnapshot: q(`INSERT OR IGNORE INTO snapshots (id, run_id, player_id, stamp, round, wins, losses, warrior_id, name, code, created)
      VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`),
    snapshot: q('SELECT * FROM snapshots WHERE id = ?'),
    pool: q(`SELECT s.* FROM snapshots s JOIN runs r ON r.id = s.run_id
      WHERE s.stamp = ? AND s.round = ? AND s.player_id != ? AND r.good = 1 AND s.wins BETWEEN ? AND ?
      ORDER BY s.created DESC LIMIT 200`),
    served: q('SELECT * FROM served WHERE run_id = ? AND round = ?'),
    servedFor: q('SELECT sv.round, sv.seat, sv.side, s.id, s.code, s.name, s.run_id, s.player_id FROM served sv JOIN snapshots s ON s.id = sv.snapshot_id WHERE sv.run_id = ?'),
    bestCrowned: q(`SELECT * FROM runs WHERE player_id = ? AND crowned = 1 AND good = 1 AND live IS NULL
      ORDER BY wins DESC, losses ASC, updated DESC LIMIT 10`),
    serve: q('INSERT OR IGNORE INTO served (run_id, round, snapshot_id, seat, side) VALUES (?, ?, ?, ?, ?)'),
    duoServe: q('INSERT OR IGNORE INTO duo_served (run_id, round, face, builds, gift, leads) VALUES (?, ?, ?, ?, ?, ?)'),
    duoServed: q('SELECT round, face, builds, gift, leads FROM duo_served WHERE run_id = ?'),
    save: q('SELECT data, updated FROM saves WHERE player_id = ?'),
    putSave: q('INSERT INTO saves (player_id, data, updated) VALUES (?, ?, ?) ON CONFLICT(player_id) DO UPDATE SET data = excluded.data, updated = excluded.updated'),
    daily: q('SELECT * FROM daily WHERE date = ? AND player_id = ?'),
    addDaily: q(`INSERT INTO daily (date, player_id, warrior_id, wins, losses, lives, crowned, rounds, created)
      VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`),
    stand: q('SELECT * FROM stands WHERE date = ? AND player_id = ?'),
    addStand: q('INSERT INTO stands (date, player_id, warrior_id, beaten, ticks, created) VALUES (?, ?, ?, ?, ?, ?)'),
    standBoard: q(`SELECT s.*, p.name FROM stands s JOIN players p ON p.id = s.player_id WHERE s.date = ?
      ORDER BY s.beaten DESC, s.ticks ASC, s.created ASC`),
    addChallenge: q('INSERT INTO challenges (id, owner_id, warrior_id, round, code, custom, created) VALUES (?, ?, ?, ?, ?, ?, ?)'),
    challenge: q('SELECT c.*, p.name AS owner_name FROM challenges c JOIN players p ON p.id = c.owner_id WHERE c.id = ?'),
    challengesSince: q('SELECT COUNT(*) AS n FROM challenges WHERE owner_id = ? AND created > ?'),
    challengesOf: q(`SELECT c.*, COUNT(a.id) AS answers, SUM(a.outcome = 'win') AS wins, SUM(a.outcome = 'loss') AS losses
      FROM challenges c LEFT JOIN challenge_answers a ON a.challenge_id = c.id
      WHERE c.owner_id = ? GROUP BY c.id ORDER BY c.created DESC LIMIT ?`),
    addAnswer: q(`INSERT OR IGNORE INTO challenge_answers (challenge_id, owner_id, challenger_id, challenger_name, challenger_warrior,
      outcome, code, created) VALUES (?, ?, ?, ?, ?, ?, ?, ?)`),
    answer: q('SELECT * FROM challenge_answers WHERE challenge_id = ? AND challenger_id = ?'),
    answerCount: q('SELECT COUNT(*) AS n FROM challenge_answers WHERE challenge_id = ?'),
    answersFor: q('SELECT * FROM challenge_answers WHERE owner_id = ? ORDER BY id DESC LIMIT ?'),
    board: q(`SELECT d.*, p.name FROM daily d JOIN players p ON p.id = d.player_id WHERE d.date = ?
      ORDER BY d.crowned DESC, d.wins DESC, d.lives DESC, d.losses ASC, d.rounds ASC, d.created ASC`),
    picksPool: q(`SELECT s.* FROM snapshots s JOIN runs r ON r.id = s.run_id
      WHERE s.stamp = ? AND s.round >= ? AND s.created > ? AND r.good = 1 ORDER BY s.created DESC LIMIT 500`),
    picksDay: q('SELECT * FROM picks_days WHERE date = ?'),
    addPicksDay: q('INSERT OR IGNORE INTO picks_days (date, stamp, data, created) VALUES (?, ?, ?, ?)'),
    pickOf: q('SELECT * FROM picks WHERE date = ? AND player_id = ?'),
    addPick: q('INSERT OR IGNORE INTO picks (date, player_id, calls, right, hows, created) VALUES (?, ?, ?, ?, ?, ?)'),
    picksBoard: q(`SELECT k.*, p.name FROM picks k JOIN players p ON p.id = k.player_id WHERE k.date = ?
      ORDER BY k.right DESC, k.hows DESC, k.created ASC`),
    pickDates: q('SELECT date FROM picks WHERE player_id = ? ORDER BY date DESC LIMIT 400'),
    picksAllTime: q(`SELECT k.player_id, p.name, SUM(k.right) AS right, SUM(k.hows) AS hows, COUNT(*) AS days
      FROM picks k JOIN players p ON p.id = k.player_id GROUP BY k.player_id
      ORDER BY right DESC, hows DESC, days ASC, MIN(k.created) ASC`),
  };
  return {
    db,
    addPlayer: (p) => st.addPlayer.run(p.id, p.tokenHash, p.name, p.created),
    playerByToken: (hash) => plain(st.playerByToken.get(hash)),
    addGhostFight: (g) =>
      st.addGhostFight.run(g.runId, g.round, g.snapshotId, g.ownerId, g.challengerId, g.challengerName, g.challengerWarrior, g.ghostWarrior,
        g.outcome, g.code, g.created),
    ghostFights: (ownerId, since, limit) => st.ghostFights.all(ownerId, since, limit).map(plain),
    ghostRecord: (ownerId) => Object.fromEntries(st.ghostRecord.all(ownerId).map((r) => [r.outcome, r.n])),
    week: (stamp, since, limit) => st.week.all(stamp, since, limit).map(plain),
    rename: (id, name) => st.rename.run(name, id),
    addRun: (r) => st.addRun.run(r.id, r.playerId, r.seed, r.stamp, r.created, r.created, r.live ? JSON.stringify(r.live) : null),
    run: (id) => {
      const r = plain(st.run.get(id));
      if (r) r.live = r.live ? JSON.parse(r.live) : null;
      return r;
    },
    runsSince: (playerId, since) => st.runsToday.get(playerId, since).n,
    updateRun: (id, u) => st.updateRun.run(u.updated, u.warriorId, u.fights, u.wins, u.losses, u.status, u.crowned ? 1 : 0, id),
    spoilRun: (id, now) => st.spoilRun.run(now, id),
    addSnapshot: (s) => st.addSnapshot.run(s.id, s.runId, s.playerId, s.stamp, s.round, s.wins, s.losses, s.warriorId, s.name, s.code, s.created),
    snapshot: (id) => plain(st.snapshot.get(id)),
    pool: (stamp, round, playerId, minWins, maxWins) => st.pool.all(stamp, round, playerId, minWins, maxWins).map(plain),
    served: (runId, round) => plain(st.served.get(runId, round)),
    servedFor: (runId) => st.servedFor.all(runId).map(plain),
    /** A player's crowned runs, best first (most wins, fewest losses). */
    bestCrowned: (playerId) => st.bestCrowned.all(playerId).map(plain),
    serve: (runId, round, snapshotId, seat, side) => st.serve.run(runId, round, snapshotId, seat ?? null, side ?? null),
    /** A Duo lobby run's round: face, { seat: snapshot id }, a gift, and a relay lobby's leads ({ team: 0|1 }). */
    duoServe: (runId, round, face, builds, gift = null, leads = null) =>
      st.duoServe.run(runId, round, face, JSON.stringify(builds), gift ? JSON.stringify(gift) : null, leads ? JSON.stringify(leads) : null),
    /** A Duo lobby run's rounds as served: { round: { face, builds: { seat: snapshot id }, gift?, leads? } }. */
    duoServed: (runId) =>
      Object.fromEntries(st.duoServed.all(runId).map((r) => [r.round, { face: r.face, builds: JSON.parse(r.builds),
        ...(r.gift ? { gift: JSON.parse(r.gift) } : {}), ...(r.leads ? { leads: JSON.parse(r.leads) } : {}) }])),
    save: (playerId) => plain(st.save.get(playerId)),
    putSave: (playerId, data, now) => st.putSave.run(playerId, data, now),
    daily: (date, playerId) => plain(st.daily.get(date, playerId)),
    addDaily: (d) => st.addDaily.run(d.date, d.playerId, d.warriorId, d.wins, d.losses, d.lives, d.crowned ? 1 : 0, d.rounds, d.created),
    board: (date) => st.board.all(date).map(plain),
    stand: (date, playerId) => plain(st.stand.get(date, playerId)),
    addStand: (s) => st.addStand.run(s.date, s.playerId, s.warriorId, s.beaten, s.ticks, s.created),
    /** A day's stands, best first: more foes held, then fewer ticks fought. */
    standBoard: (date) => st.standBoard.all(date).map(plain),
    /** Throws on a taken id (the caller draws another). */
    addChallenge: (c) => st.addChallenge.run(c.id, c.ownerId, c.warriorId, c.round ?? null, c.code, c.custom ?? null, c.created),
    challenge: (id) => plain(st.challenge.get(id)),
    challengesSince: (ownerId, since) => st.challengesSince.get(ownerId, since).n,
    /** A player's challenges, newest first, with their answers counted. */
    challengesOf: (ownerId, limit) => st.challengesOf.all(ownerId, limit).map(plain),
    /** False when this friend has answered it already. */
    addAnswer: (a) =>
      st.addAnswer.run(a.challengeId, a.ownerId, a.challengerId, a.challengerName, a.challengerWarrior, a.outcome, a.code, a.created).changes > 0,
    answer: (challengeId, challengerId) => plain(st.answer.get(challengeId, challengerId)),
    answerCount: (challengeId) => st.answerCount.get(challengeId).n,
    answersFor: (ownerId, limit) => st.answersFor.all(ownerId, limit).map(plain),
    picksPool: (stamp, minRound, since) => st.picksPool.all(stamp, minRound, since).map(plain),
    /** A day's matchups, or null before they're dealt. */
    picksDay: (date) => {
      const d = plain(st.picksDay.get(date));
      return d ? { ...d, data: JSON.parse(d.data) } : null;
    },
    /** Keeps a day's matchups; false if another request dealt them first. */
    addPicksDay: (date, stamp, data, created) => st.addPicksDay.run(date, stamp, JSON.stringify(data), created).changes > 0,
    pickOf: (date, playerId) => {
      const k = plain(st.pickOf.get(date, playerId));
      return k ? { ...k, calls: JSON.parse(k.calls) } : null;
    },
    /** False when this player has called the day already. */
    addPick: (k) => st.addPick.run(k.date, k.playerId, JSON.stringify(k.calls), k.right, k.hows, k.created).changes > 0,
    picksBoard: (date) => st.picksBoard.all(date).map(plain),
    pickDates: (playerId) => st.pickDates.all(playerId).map((r) => r.date),
    /** Every caller's days together, best first: most right, then hows, then fewer days. */
    picksAllTime: () => st.picksAllTime.all().map(plain),
    close: () => db.close(),
  };
}
