/**
 * Which battlefield a round is fought on. Drawn from its own rng stream
 * (the run seed and the round), so adding arenas never shifts any other
 * random draw. Round 1 is always the open field.
 */
import { ARENAS, ARENA_IDS } from '../data/arenas.js';
import { createRng } from './rng.js';

export function arenaFor(seed, round) {
  if (round <= 1) return 'open-field';
  const rng = createRng(`${seed}:arena:${round}`);
  return rng.weighted(ARENA_IDS.map((id) => [id, ARENAS[id].weight]));
}

/** The arena of a run's current round. */
export const arenaForRun = (run) => arenaFor(run.seed, run.round);
