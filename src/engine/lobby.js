/**
 * The warrior draft at the start of a run.
 *
 * Six seats, you and five bot rivals, pick in a seeded random order, and
 * each warrior goes to one seat, so a rival can take the warrior you wanted.
 * The rivals are the opponents you meet over the run, in pick order,
 * cycling (see opponentForRun in bot.js).
 *
 * Each draft offers OFFERED warriors drawn from the whole roster, so the
 * field changes from run to run. Rivals may take any of them; you may take
 * only warriors you've recruited (src/engine/unlocks.js), and the draft
 * offers enough of those that one is always left for you.
 *
 * Each rival has a name and a style (src/data/rivals.js), the way it shops
 * and fights. A nemesis, a rival who beat you twice in an earlier run, can
 * take a seat with the warrior it had then.
 *
 * An era draft (the run's mutator, data/eras.js) offers only that era's
 * warriors, every one of them yours to pick, and a nemesis of another age
 * stays away.
 *
 * The draft is plain JSON like the run, and everything in it follows from
 * the seed, the nemesis, the mutator and the player's pick.
 */
import { BOT_RULES } from '../data/bots.js';
import { CHAMPION_RULES } from '../data/champions.js';
import { NEMESIS_RULES, RIVAL_NAMES, RIVAL_STYLES, RIVAL_STYLE_IDS } from '../data/rivals.js';
import { UNLOCK_RULES } from '../data/unlocks.js';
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

/**
 * A new draft, with the bots ahead of you already picked.
 * @param {string[]|null} [unlocked] the warriors you may pick (your
 *   profile's roster); null for all of them, as in the daily challenge.
 *   Warriors you may not pick are listed in the draft's `locked`.
 * @param {object|null} [nemesis] { name, style, warriorId }: your nemesis,
 *   who takes a rival seat (NEMESIS_RULES.seat) with their warrior.
 * @param {string|null} [mutator] the run's mutator: an era draft keeps to
 *   its era (and sets the draft's `mutator`); any other changes nothing
 *   here, and is set on the draft by whoever makes the run.
 */
export function createDraft(seed, unlocked = null, nemesis = null, mutator = null) {
  const rng = createRng(`${seed}:draft`);
  const order = shuffled(rng, [PLAYER, ...RIVAL_SEATS]);
  const era = Run.eraWarriors(mutator);
  if (era && nemesis && !era.includes(nemesis.warriorId)) nemesis = null;
  const pool = shuffled(rng, era ?? WARRIOR_IDS);
  const field = pool.slice(0, OFFERED);
  const open = new Set(era ?? unlocked ?? WARRIOR_IDS);
  // Too few you may pick: swap warriors you can't, last drawn first, for
  // ones you can from further down the shuffle. No extra draws, so the
  // seed's draft is otherwise unchanged.
  const need = Math.min(UNLOCK_RULES.draftMinOpen, open.size);
  const extra = pool.slice(OFFERED).filter((w) => open.has(w));
  for (let i = field.length - 1; i >= 0 && field.filter((w) => open.has(w)).length < need && extra.length; i--) {
    if (!open.has(field[i])) field[i] = extra.shift();
  }
  // This draft's field, kept in roster order.
  const drawn = new Set(field);
  let offered = WARRIOR_IDS.filter((w) => drawn.has(w));
  // Each rival's favourite warriors, best first.
  const prefs = Object.fromEntries(RIVAL_SEATS.map((seat) => [seat, shuffled(rng, offered)]));
  const rivals = rivalsOf(seed, nemesis?.name);
  const picks = {};
  if (nemesis) {
    // The nemesis brings their warrior: it's theirs from the start. They're
    // the third rival you meet (rivalFor), so not your first fight.
    const seat = order.filter((s) => s !== PLAYER)[NEMESIS_RULES.seat];
    rivals[seat] = { name: nemesis.name, style: nemesis.style, nemesis: true };
    picks[seat] = nemesis.warriorId;
    if (!drawn.has(nemesis.warriorId)) {
      drawn.add(nemesis.warriorId);
      offered = WARRIOR_IDS.filter((w) => drawn.has(w));
    }
  }
  const draft = { version: 1, seed: String(seed), order, offered, prefs, picks, turn: 0, rivals };
  if (era) draft.mutator = mutator;
  const locked = offered.filter((w) => !open.has(w));
  if (locked.length) draft.locked = locked;
  botsPick(draft);
  return draft;
}

/**
 * Each rival seat's name and style, from rngs of their own so the draft's
 * draws are as before. The style's first draw is the one that always made
 * a rival smart or random (bot.js rivalOpponent before styles).
 */
export function rivalsOf(seed, taken = null) {
  const names = shuffled(createRng(`${seed}:names`), RIVAL_NAMES).filter((n) => n !== taken);
  const smart = RIVAL_STYLE_IDS.filter((id) => RIVAL_STYLES[id].weight > 0);
  const total = smart.reduce((t, id) => t + RIVAL_STYLES[id].weight, 0);
  return Object.fromEntries(
    RIVAL_SEATS.map((seat, i) => {
      const rng = createRng(`${seed}:rival:${seat}`);
      let style = 'wildcard';
      if (rng.chance(BOT_RULES.smartShare)) {
        let x = rng.next() * total;
        style = smart.find((id) => (x -= RIVAL_STYLES[id].weight) < 0) ?? smart[0];
      }
      return [seat, { name: names[i], style }];
    }),
  );
}

/** Offered warriors nobody has taken yet, in roster order. */
export function available(draft) {
  const taken = new Set(Object.values(draft.picks));
  return draft.offered.filter((w) => !taken.has(w));
}

/** The available warriors you may pick: not taken, and recruited. */
export function pickable(draft) {
  return available(draft).filter((w) => !draft.locked?.includes(w));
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
    // A nemesis came with their warrior.
    if (!draft.picks[seat]) draft.picks[seat] = draft.prefs[seat].find((w) => free.includes(w));
    draft.turn++;
  }
}

/** The player's pick; the bots after them pick straight away. */
export function pick(draft, warriorId) {
  if (onTheClock(draft) !== PLAYER) return { ok: false, error: 'Not your pick.' };
  if (!available(draft).includes(warriorId)) return { ok: false, error: 'Already taken.' };
  if (draft.locked?.includes(warriorId)) return { ok: false, error: 'You have not recruited this warrior yet.' };
  draft.picks[PLAYER] = warriorId;
  draft.turn++;
  botsPick(draft);
  return { ok: true };
}

/** What a run keeps of the draft: the seats in pick order and the rivals you'll meet. */
export function lobbyOf(draft) {
  return {
    order: [...draft.order],
    rivals: draft.order.filter((s) => s !== PLAYER).map((seat) => ({ seat, warriorId: draft.picks[seat], ...draft.rivals?.[seat] })),
  };
}

/** The run that starts from a finished draft. */
export function startRun(draft) {
  if (!isDone(draft)) throw new Error('The draft is not finished.');
  return Run.createRun(draft.picks[PLAYER], draft.seed, lobbyOf(draft), draft.heroic ?? 0, draft.mutator ?? null, draft.kit ?? null);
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
