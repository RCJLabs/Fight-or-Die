/**
 * Unlocks: the warriors you start with, and how you recruit the rest
 * (src/engine/unlocks.js). You recruit a warrior by beating it, as a rival
 * or as a champion's warrior, winsToRecruit times, over any number of
 * runs. The daily challenge offers every warrior, recruited or not, and
 * its fights count too.
 */
export const UNLOCK_RULES = {
  /** The roster you start with: the first twelve, from the game's first wave. */
  starting: ['samurai', 'knight', 'viking', 'roman', 'spartan', 'aztec', 'mongol', 'zulu', 'celt', 'janissary', 'rajput', 'ming'],
  /** Wins over a warrior that recruit it. */
  winsToRecruit: 2,
  /**
   * A draft offers at least this many warriors you can pick: one more than
   * the rivals who might pick before you, so one is always left.
   */
  draftMinOpen: 6,
};
