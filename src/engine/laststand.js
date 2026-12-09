/**
 * Last stand (data/laststand.js): one life against foe after foe, the same
 * foes for everyone on a day, no market. Your warrior comes drafted for the
 * day; tactics change between fights; after a foe beaten you may take one
 * piece of their gear. Blood and wounds carry over, a little healed. Pure
 * and deterministic: a stand is its day, its warrior and its log, which
 * replayStand plays back (the server's check).
 */
import { GEAR_SLOTS } from '../data/constants.js';
import { ITEMS } from '../data/items/index.js';
import { STAND_RULES } from '../data/laststand.js';
import { WARRIORS, WARRIOR_IDS } from '../data/warriors.js';
import { draftBot, opponentFor } from './bot.js';
import { simulateFight } from './combat.js';
import { createRng } from './rng.js';
import * as Run from './run.js';

const LOCS = ['head', 'torso', 'arms', 'legs'];

/** The day's seed: everyone's stand on a date meets the same foes. */
export const standSeed = (date) => `stand:${date}`;

/**
 * The day's warrior: everyone's stand on a date has it, since warriors
 * hold the pass very differently (about 3 to 7 foes on average, npm run
 * sim -- stand), and the day's board compares like with like.
 */
export function standWarrior(date) {
  return createRng(`${standSeed(date)}:warrior`).pick(WARRIOR_IDS);
}

/** A new stand: the day's warrior (or another, to practice) as drafted for the day, whole. */
export function createStand(date, warriorId = standWarrior(date)) {
  if (!Object.hasOwn(WARRIORS, warriorId)) throw new Error(`Unknown warrior: ${warriorId}`);
  const seed = standSeed(date);
  const { build } = draftBot(warriorId, STAND_RULES.startRound, `${seed}:you:${warriorId}`, 'smart');
  return {
    version: 1,
    date,
    seed,
    warriorId,
    loadout: structuredClone(build.loadout),
    perks: [...(build.perks ?? [])],
    relics: [...(build.relics ?? [])],
    tactics: structuredClone(build.tactics),
    blood: 100,
    wounds: { head: 0, torso: 0, arms: 0, legs: 0 },
    beaten: 0,
    status: 'ready',
    offer: null,
    history: [],
    log: [],
  };
}

/** How many rounds foe i is drafted to. */
export const foeRound = (i) => Math.min(STAND_RULES.lastFoe, Math.floor(STAND_RULES.firstFoe + i * STAND_RULES.foeStep));

/** The day's foe i (from 0): { warriorId, personality, build }, the same for everyone. */
export function standFoe(seed, i) {
  return opponentFor(`${seed}:foe:${i}`, foeRound(i));
}

/** The stand's next foe. */
export const nextFoe = (stand) => standFoe(stand.seed, stand.history.length);

/** Your build as it goes into the next fight: wounds and blood carried. */
export function standBuild(stand) {
  const build = { warriorId: stand.warriorId, loadout: structuredClone(stand.loadout), perks: [...stand.perks], relics: [...stand.relics], tactics: structuredClone(stand.tactics) };
  const wounds = Object.fromEntries(LOCS.filter((l) => stand.wounds[l] > 0).map((l) => [l, stand.wounds[l]]));
  if (Object.keys(wounds).length) build.wounds = wounds;
  if (stand.blood < 100) build.blood = stand.blood;
  return build;
}

/** The seed of the stand's fight i. */
export const fightSeed = (stand, i) => `${stand.seed}:fight:${i}`;

function note(stand, ...op) {
  stand.log.push(op);
}

/**
 * Fights the next foe. A win (or a draw: it holds) counts a foe beaten;
 * the blood and wounds left carry over, healed a little. A win offers a
 * piece of the foe's gear to take (take / leave) before the next fight. A
 * loss ends the stand. Returns { ok, result, foe }.
 */
export function fight(stand) {
  if (stand.status !== 'ready') return { ok: false, error: stand.status === 'spoils' ? 'Take a piece or leave it first.' : 'The stand is over.' };
  const i = stand.history.length;
  const foe = standFoe(stand.seed, i);
  const result = simulateFight(standBuild(stand), foe.build, fightSeed(stand, i));
  const outcome = result.winner === 'a' ? 'win' : result.winner === 'b' ? 'loss' : 'draw';
  stand.history.push({ foe: foe.warriorId, outcome, method: result.method, ticks: result.ticks, blood: result.final.a.blood, wounds: { ...result.final.a.wounds } });
  note(stand, 'fight');
  if (outcome === 'loss' || (outcome === 'draw' && !STAND_RULES.drawHolds)) {
    stand.status = 'over';
    return { ok: true, result, foe };
  }
  stand.beaten++;
  // What the fight left, healed a little.
  stand.blood = Math.min(100, result.final.a.blood + STAND_RULES.heal.blood);
  for (const l of LOCS) stand.wounds[l] = Math.max(0, (result.final.a.wounds[l] ?? 0) - STAND_RULES.heal.wounds);
  if (stand.beaten >= STAND_RULES.maxFoes) {
    stand.status = 'over';
    return { ok: true, result, foe };
  }
  stand.offer = outcome === 'win' ? spoilsOf(stand, foe.build, i) : null;
  stand.status = stand.offer ? 'spoils' : 'ready';
  return { ok: true, result, foe };
}

/** Up to STAND_RULES.spoils pieces of a beaten foe's gear you don't hold, drawn from the day's seed. */
function spoilsOf(stand, build, i) {
  const rng = createRng(`${stand.seed}:spoils:${i}`);
  let pool = GEAR_SLOTS.map((slot) => build.loadout?.[slot]).filter((e) => e && ITEMS[e.id] && stand.loadout[ITEMS[e.id].slot]?.id !== e.id);
  const options = [];
  while (options.length < STAND_RULES.spoils && pool.length) {
    const e = rng.pick(pool);
    options.push({ id: e.id, q: e.q ?? 1 });
    pool = pool.filter((x) => x !== e);
  }
  return options.length ? options : null;
}

/** Takes piece i of the offer: it takes its slot, stars and all. */
export function take(stand, i) {
  if (stand.status !== 'spoils') return { ok: false, error: 'Nothing to take.' };
  const e = stand.offer[i];
  if (!e) return { ok: false, error: 'Nothing there.' };
  stand.loadout[ITEMS[e.id].slot] = { id: e.id, q: e.q };
  stand.offer = null;
  stand.status = 'ready';
  note(stand, 'take', i);
  return { ok: true };
}

/** Leaves the offer. */
export function leave(stand) {
  if (stand.status !== 'spoils') return { ok: false, error: 'Nothing to leave.' };
  stand.offer = null;
  stand.status = 'ready';
  note(stand, 'leave');
  return { ok: true };
}

/** Tactics between fights (Run.setTactic, Run.setSwitch), logged as the stand's. */
export function setTactic(stand, key, value) {
  if (stand.status === 'over') return { ok: false, error: 'The stand is over.' };
  const res = Run.setTactic({ tactics: stand.tactics }, key, value);
  if (res.ok) note(stand, 'setTactic', key, value);
  return res;
}

export function setSwitch(stand, key, value) {
  if (stand.status === 'over') return { ok: false, error: 'The stand is over.' };
  const res = Run.setSwitch({ tactics: stand.tactics }, key, value);
  if (res.ok) note(stand, 'setSwitch', key, value);
  return res;
}

const ACTIONS = { fight: [fight, 0], take: [take, 1], leave: [leave, 0], setTactic: [setTactic, 2], setSwitch: [setSwitch, 2] };

/** The most log entries a stand may have. */
export const MAX_STAND_LOG = 2000;

/**
 * Plays a stand back from its day, warrior and log (the server's check):
 * { ok, stand } or { ok: false, error, at }.
 */
export function replayStand(claim) {
  const fail = (error, at = null) => ({ ok: false, error, at });
  const { date, log } = claim ?? {};
  if (typeof date !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(date)) return fail('Bad date.');
  const warriorId = claim.warriorId ?? standWarrior(date);
  if (typeof warriorId !== 'string' || !Object.hasOwn(WARRIORS, warriorId)) return fail('Unknown warrior.');
  if (!Array.isArray(log) || log.length > MAX_STAND_LOG) return fail('Bad log.');
  const stand = createStand(date, warriorId);
  for (let i = 0; i < log.length; i++) {
    const op = log[i];
    const a = Array.isArray(op) ? ACTIONS[op[0]] : null;
    if (!a || op.length !== a[1] + 1) return fail(`Unknown action ${op?.[0]}.`, i);
    const res = a[0](stand, ...op.slice(1));
    if (!res?.ok) return fail(`${op[0]} failed: ${res?.error ?? 'no result'}`, i);
  }
  return { ok: true, stand };
}
