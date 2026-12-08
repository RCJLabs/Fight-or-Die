/**
 * Pick the winner, the daily: five matchups a day between real players'
 * builds from the ghost pool (snapshots), the same for everyone. You call
 * each winner, and how if you like; the server fights them and scores the
 * calls, once a player a day, and keeps a board.
 *
 * A day's matchups are dealt the first time anyone asks for them and kept
 * (picks_days), so they don't change as the pool grows. The fights' seeds
 * stay on the server until you've called: the builds alone don't tell the
 * result. Where the pool is thin, a bot's build takes a side.
 */
import { WARRIOR_IDS, WARRIORS } from '../src/data/warriors.js';
import { arenaFor } from '../src/engine/arena.js';
import { draftBot } from '../src/engine/bot.js';
import { simulateFight } from '../src/engine/combat.js';
import { decodeBuild, encodeBuild, encodeFight } from '../src/engine/replay.js';

export const PICKS_RULES = {
  /** Matchups a day. */
  count: 5,
  /** Builds from rounds this late or later: grown, not starting kits. */
  minRound: 5,
  /** The two sides' rounds differ by at most this. */
  roundGap: 2,
  /** Ghosts from this far back. */
  poolDays: 21,
  /** The ways a call can say a fight ends (no twist's customs here). */
  hows: ['killed', 'bled out', 'decision'],
};

const pick = (random, arr) => arr[Math.floor(random() * arr.length)];

/**
 * Deals a day's matchups from the pool (snapshot rows, newest first):
 * [{ a, b, seed, arena }], each side { name, warriorId, round, code }.
 * Two sides are never the same player's, and rarely the same warrior.
 */
export function dealPicks(date, pool, random) {
  const out = [];
  const used = new Set();
  const side = (s) => ({ name: s.name, warriorId: s.warrior_id, round: s.round, code: s.code, ghost: true });
  const bot = (round) => {
    const warriorId = pick(random, WARRIOR_IDS);
    const { build } = draftBot(warriorId, round, `picks:${date}:bot:${out.length}:${Math.floor(random() * 1e9)}`, 'smart');
    return { name: null, warriorId, round, code: encodeBuild({ build, round }), ghost: false };
  };
  for (let i = 0; i < PICKS_RULES.count; i++) {
    const free = pool.filter((s) => !used.has(s.id));
    let a = free.length ? pick(random, free) : null;
    let b = null;
    if (a) {
      used.add(a.id);
      const near = free.filter((s) => s.id !== a.id && s.player_id !== a.player_id && Math.abs(s.round - a.round) <= PICKS_RULES.roundGap);
      const other = near.filter((s) => s.warrior_id !== a.warrior_id);
      b = other.length ? pick(random, other) : near.length ? pick(random, near) : null;
      if (b) used.add(b.id);
    }
    const round = a?.round ?? PICKS_RULES.minRound + Math.floor(random() * 6);
    const sa = a ? side(a) : bot(round);
    const sb = b ? side(b) : bot(round);
    const seed = `picks:${date}:${i}:${Math.floor(random() * 1e12).toString(36)}`;
    out.push({ a: sa, b: sb, seed, arena: arenaFor(seed, Math.max(sa.round, sb.round), null) });
  }
  return out;
}

/** A side as players see it before calling: no seed. */
export const shownSide = (s) => ({ name: s.name, warriorId: s.warriorId, round: s.round, code: s.code, ghost: s.ghost });

const label = (s) => (s.name ? `${s.name}’s ${WARRIORS[s.warriorId].name}` : `A rival ${WARRIORS[s.warriorId].name}`);

/** A matchup fought: { outcome (a's), method, ticks, code }, or null if a build won't decode. */
export function fightPick(m) {
  const a = decodeBuild(m.a.code);
  const b = decodeBuild(m.b.code);
  if (!a.ok || !b.ok) return null;
  const r = simulateFight(a.entry.build, b.entry.build, m.seed, { arena: m.arena });
  const outcome = r.winner === 'a' ? 'win' : r.winner === 'b' ? 'loss' : 'draw';
  const names = { a: label(m.a), b: label(m.b) };
  const code = encodeFight({ a: a.entry.build, b: b.entry.build, seed: m.seed, arena: m.arena, names, round: Math.max(m.a.round, m.b.round) });
  return { outcome, method: r.method, ticks: r.ticks, names, code };
}

/** Checks a player's calls: [{ w: 'a' | 'b', how: '' | a PICKS_RULES.hows }] × count. Returns an error or null. */
export function badCalls(calls) {
  if (!Array.isArray(calls) || calls.length !== PICKS_RULES.count) return `Send ${PICKS_RULES.count} calls.`;
  for (const c of calls) {
    if (!c || (c.w !== 'a' && c.w !== 'b')) return 'Each call names side a or b.';
    if (c.how != null && c.how !== '' && !PICKS_RULES.hows.includes(c.how)) return 'Unknown way to win.';
  }
  return null;
}

/** Scores calls against the results: { right, hows, verdicts: [{ right, how }] }. */
export function scoreCalls(calls, results) {
  const verdicts = calls.map((c, i) => {
    const r = results[i];
    const right = !!r && ((c.w === 'a' && r.outcome === 'win') || (c.w === 'b' && r.outcome === 'loss'));
    return { right, how: right && !!c.how && c.how === r.method };
  });
  return { right: verdicts.filter((v) => v.right).length, hows: verdicts.filter((v) => v.how).length, verdicts };
}
