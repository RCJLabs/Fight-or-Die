/**
 * Historical scenarios (data/scenarios.js): your build and the foe's for
 * each fight of a ladder, the fight itself, and the stars a record earns.
 *
 * A scenario's state lives in the client: picks (slot → item id or null,
 * from the scenario's choices), tactics, and a log of attempts per fight
 * ({ won, blood, ticks, picks, tactics }). A fight is seeded by the
 * scenario, the fight and the attempt, so a retry is a new fight, and the
 * same attempt with the same choices always plays out the same.
 */
import { GEAR_SLOTS } from '../data/constants.js';
import { ITEMS } from '../data/items/index.js';
import { scenarioById, SCENARIOS } from '../data/scenarios.js';
import { DEFAULT_TACTICS, TACTIC_OPTIONS } from '../data/tactics.js';
import { WARRIORS } from '../data/warriors.js';
import { emptyLoadout } from './builds.js';
import { simulateFight } from './combat.js';

/** The default picks: each choice's first option. */
export function defaultPicks(scn) {
  return Object.fromEntries(Object.entries(scn.choices ?? {}).map(([slot, opts]) => [slot, opts[0]]));
}

/** Picks with anything not on offer put back to the default. */
export function cleanPicks(scn, picks = {}) {
  const out = defaultPicks(scn);
  for (const [slot, opts] of Object.entries(scn.choices ?? {}))
    if (picks && Object.hasOwn(picks, slot) && opts.includes(picks[slot])) out[slot] = picks[slot];
  return out;
}

/** Tactics with anything unknown put back to the default. */
export function cleanTactics(tactics = {}) {
  const out = { ...DEFAULT_TACTICS };
  for (const key of Object.keys(TACTIC_OPTIONS))
    if (TACTIC_OPTIONS[key].some((o) => o.id === tactics?.[key])) out[key] = tactics[key];
  return out;
}

/** Your build in a scenario, with these picks and tactics. */
export function scenarioBuild(scn, picks, tactics) {
  const loadout = emptyLoadout();
  for (const [slot, id] of Object.entries(scn.kit)) loadout[slot] = { id, q: 1 };
  for (const [slot, id] of Object.entries(cleanPicks(scn, picks))) loadout[slot] = id ? { id, q: 1 } : null;
  return { warriorId: scn.warriorId, loadout, perks: [...(scn.perks ?? [])], relics: [], tactics: cleanTactics(tactics) };
}

/** The foe's build in fight i. A kit entry is an id, or [id, quality]. */
export function foeBuild(scn, i) {
  const f = scn.fights[i];
  const loadout = emptyLoadout();
  for (const [slot, e] of Object.entries(f.kit)) loadout[slot] = Array.isArray(e) ? { id: e[0], q: e[1] } : { id: e, q: 1 };
  return {
    warriorId: f.warriorId,
    loadout,
    perks: [...(f.perks ?? [])],
    relics: [...(f.relics ?? [])],
    tactics: { ...DEFAULT_TACTICS, ...(f.tactics ?? {}) },
  };
}

export const scenarioSeed = (scn, i, attempt) => `scenario:${scn.id}:${i}:${attempt}`;

/**
 * Fights fight i of a scenario (attempt counts from 0). names: { a, b } for
 * the log. Returns the fight result and what goes in the log.
 */
export function scenarioFight(scn, i, picks, tactics, attempt, names = null) {
  const you = scenarioBuild(scn, picks, tactics);
  const f = scn.fights[i];
  const opts = { arena: f.arena ?? null };
  if (names) opts.names = names;
  const result = simulateFight(you, foeBuild(scn, i), scenarioSeed(scn, i, attempt), opts);
  return {
    result,
    entry: {
      won: result.winner === 'a',
      blood: result.final.a.blood,
      ticks: result.ticks,
      picks: cleanPicks(scn, picks),
      tactics: cleanTactics(tactics),
    },
  };
}

/** The attempt that won fight i, or null. */
const winOf = (attempts) => (attempts ?? []).find((a) => a.won) ?? null;

/**
 * The stars a log earns: { stars, done, flawless, goal }. log[i] is fight
 * i's attempts in order. The goal counts only once the ladder is done.
 */
export function scenarioStars(scn, log) {
  const wins = scn.fights.map((_, i) => winOf(log?.[i]));
  const done = wins.every(Boolean);
  const flawless = done && scn.fights.every((_, i) => log[i][0]?.won === true);
  let goal = false;
  if (done) {
    const g = scn.goal;
    const last = wins[wins.length - 1];
    if (g.kind === 'tactic') goal = wins.every((w) => w.tactics?.[g.key] === g.value);
    else if (g.kind === 'blood') goal = wins.every((w) => w.blood >= g.min);
    else if (g.kind === 'without') goal = (last.picks?.[g.slot] ?? null) === null;
    else if (g.kind === 'ticks') goal = last.ticks <= g.max;
  }
  return { stars: (done ? 1 : 0) + (flawless ? 1 : 0) + (goal ? 1 : 0), done, flawless, goal };
}

/** What's wrong with a scenario's data, as a list of messages (tests). */
export function scenarioProblems(scn) {
  const out = [];
  const known = (id, slot) => {
    const it = ITEMS[id];
    if (!it) out.push(`${scn.id}: unknown item ${id}`);
    else if (slot && it.slot !== slot) out.push(`${scn.id}: ${id} is a ${it.slot}, not ${slot}`);
  };
  if (!WARRIORS[scn.warriorId]) out.push(`${scn.id}: unknown warrior ${scn.warriorId}`);
  for (const [slot, id] of Object.entries(scn.kit)) known(id, slot);
  for (const [slot, opts] of Object.entries(scn.choices ?? {})) {
    if (Object.hasOwn(scn.kit, slot)) out.push(`${scn.id}: ${slot} is both kit and a choice`);
    for (const id of opts) if (id) known(id, slot);
  }
  for (const id of scn.perks ?? []) known(id, 'perk');
  if (scn.fights.length !== 3) out.push(`${scn.id}: ${scn.fights.length} fights`);
  for (const f of scn.fights) {
    if (!WARRIORS[f.warriorId]) out.push(`${scn.id}: unknown warrior ${f.warriorId}`);
    for (const [slot, e] of Object.entries(f.kit)) known(Array.isArray(e) ? e[0] : e, slot);
    for (const id of f.perks ?? []) known(id, 'perk');
    for (const id of f.relics ?? []) known(id, null);
    if (!f.text) out.push(`${scn.id}: ${f.name} has no text`);
  }
  for (const slot of Object.keys({ ...scn.kit, ...scn.choices })) if (!GEAR_SLOTS.includes(slot)) out.push(`${scn.id}: no slot ${slot}`);
  if (!['tactic', 'blood', 'without', 'ticks'].includes(scn.goal?.kind)) out.push(`${scn.id}: goal ${scn.goal?.kind}`);
  if (scn.goal?.kind === 'without' && !(scn.choices?.[scn.goal.slot] ?? []).includes(null))
    out.push(`${scn.id}: the goal needs ${scn.goal.slot} to be left empty, which no choice allows`);
  return out;
}

export { SCENARIOS, scenarioById };
