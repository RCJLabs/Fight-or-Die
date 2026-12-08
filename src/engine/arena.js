/**
 * Which battlefield a round is fought on. Drawn from its own rng stream
 * (the run seed and the round), so adding arenas never shifts any other
 * random draw. Round 1 is always the open field. A run mutator with an
 * arena (data/mutators.js) fights every round there.
 */
import { ARENAS, ARENA_IDS } from '../data/arenas.js';
import { MUTATORS } from '../data/mutators.js';
import { createRng } from './rng.js';

export function arenaFor(seed, round, mutator = null) {
  const forced = mutator ? MUTATORS[mutator]?.effect.arena : null;
  if (forced) return forced;
  if (round <= 1) return 'open-field';
  const rng = createRng(`${seed}:arena:${round}`);
  return rng.weighted(ARENA_IDS.map((id) => [id, ARENAS[id].weight]));
}

/** The arena of a run's current round. */
export const arenaForRun = (run) => arenaFor(run.seed, run.round, run.mutator ?? null);

/** The duel custom (data/customs.js) a mutator's fights are fought by, or null. */
export function customFor(mutator = null) {
  return (mutator ? MUTATORS[mutator]?.effect.custom : null) ?? null;
}

/**
 * What a run's current round is fought by, as simulateFight's opts: its
 * battlefield, and its mutator's duel custom if it has one.
 */
export function fightRulesForRun(run) {
  const custom = customFor(run.mutator ?? null);
  return custom ? { arena: arenaForRun(run), custom } : { arena: arenaForRun(run) };
}
