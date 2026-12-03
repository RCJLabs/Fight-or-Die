import { GEAR_SLOTS } from '../data/constants.js';
import { DEFAULT_TACTICS } from '../data/tactics.js';
import { WARRIORS } from '../data/warriors.js';

/**
 * A Build is everything needed to fight, and it's plain JSON so it can be
 * saved, shared, or uploaded later as an opponent snapshot.
 *   { warriorId, loadout: { [slot]: { id, q } | null }, perks: string[], tactics }
 */

export function emptyLoadout() {
  return Object.fromEntries(GEAR_SLOTS.map((s) => [s, null]));
}

/** { slot: itemId } → loadout with quality 1 */
export function kitToLoadout(kit) {
  const loadout = emptyLoadout();
  for (const [slot, id] of Object.entries(kit)) loadout[slot] = { id, q: 1 };
  return loadout;
}

/** The "standard" historical loadout, used by the matchup lab. */
export function iconicBuild(warriorId) {
  const w = WARRIORS[warriorId];
  return {
    warriorId,
    loadout: kitToLoadout(w.iconicKit),
    perks: [...w.iconicPerks],
    tactics: { ...DEFAULT_TACTICS, ...w.iconicTactics },
  };
}
