/**
 * The warrior draft at the start of a run.
 *
 * Six seats, you and five bot rivals, pick in a seeded random order, and
 * each warrior goes to one seat, so a rival can take the warrior you wanted.
 * The rivals are the opponents you meet over the run, in pick order,
 * cycling (see opponentForRun in bot.js).
 *
 * Each draft offers OFFERED warriors drawn from the whole roster, so the
 * field changes from run to run.
 *
 * The draft is plain JSON like the run, and everything in it follows from
 * the seed and the player's pick.
 */
import { CHAMPION_RULES } from '../data/champions.js';
import { WARRIOR_IDS } from '../data/warriors.js';
import { createRng } from './rng.js';
import * as Run from './run.js';

export const PLAYER = 'you';
export const RIVAL_SEATS = ['r1', 'r2', 'r3', 'r4', 'r5'];
/** How many warriors a draft offers. */
export const OFFERED = 10;

/** Fisher–Yates with the run's rng. */
function shuffled(rng, arr) {
  const a = [...arr];
  for (let i = a.length - 1; i > 0; i--) {
    const j = rng.int(0, i + 1);
    [a[i], a[j]] = [a[j], a[i]];
  }
  return a;
}

/** A new draft, with the bots ahead of you already picked. */
export function createDraft(seed) {
  const rng = createRng(`${seed}:draft`);
  const order = shuffled(rng, [PLAYER, ...RIVAL_SEATS]);
  // This draft's field, kept in roster order.
  const drawn = new Set(shuffled(rng, WARRIOR_IDS).slice(0, OFFERED));
  const offered = WARRIOR_IDS.filter((w) => drawn.has(w));
  // Each rival's favourite warriors, best first.
  const prefs = Object.fromEntries(RIVAL_SEATS.map((seat) => [seat, shuffled(rng, offered)]));
  const draft = { version: 1, seed: String(seed), order, offered, prefs, picks: {}, turn: 0 };
  botsPick(draft);
  return draft;
}

/** Offered warriors nobody has taken yet, in roster order. */
export function available(draft) {
  const taken = new Set(Object.values(draft.picks));
  return draft.offered.filter((w) => !taken.has(w));
}

/** The seat whose turn it is, or null once everyone has picked. */
export function onTheClock(draft) {
  return draft.turn < draft.order.length ? draft.order[draft.turn] : null;
}

export function isDone(draft) {
  return draft.turn >= draft.order.length;
}

/** Bots pick until it's the player's turn or the draft is over. */
function botsPick(draft) {
  while (!isDone(draft) && onTheClock(draft) !== PLAYER) {
    const seat = onTheClock(draft);
    const free = available(draft);
    draft.picks[seat] = draft.prefs[seat].find((w) => free.includes(w));
    draft.turn++;
  }
}

/** The player's pick; the bots after them pick straight away. */
export function pick(draft, warriorId) {
  if (onTheClock(draft) !== PLAYER) return { ok: false, error: 'Not your pick.' };
  if (!available(draft).includes(warriorId)) return { ok: false, error: 'Already taken.' };
  draft.picks[PLAYER] = warriorId;
  draft.turn++;
  botsPick(draft);
  return { ok: true };
}

/** What a run keeps of the draft: the seats in pick order and the rivals you'll meet. */
export function lobbyOf(draft) {
  return {
    order: [...draft.order],
    rivals: draft.order.filter((s) => s !== PLAYER).map((seat) => ({ seat, warriorId: draft.picks[seat] })),
  };
}

/** The run that starts from a finished draft. */
export function startRun(draft) {
  if (!isDone(draft)) throw new Error('The draft is not finished.');
  return Run.createRun(draft.picks[PLAYER], draft.seed, lobbyOf(draft));
}

/**
 * The rival a run meets in a round: the lobby's rivals in pick order,
 * cycling. Loot rounds, where a champion takes the rival's place, don't
 * count, so every rival is met before any is met again.
 */
export function rivalFor(lobby, round) {
  return lobby.rivals[rivalFights(round) % lobby.rivals.length];
}

/** How many rival fights come before `round`. */
export function rivalFights(round) {
  return round - 1 - CHAMPION_RULES.lootRounds.filter((r) => r < round).length;
}
