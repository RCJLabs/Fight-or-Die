/**
 * Last stand (src/engine/laststand.js): hold the pass on one life against
 * foe after foe, the same warrior and foes for everyone on a day. No market: your
 * warrior comes drafted for the day, and after each foe you beat you may
 * take one piece of their gear. Wounds and lost blood carry from fight to
 * fight, a little healed between. How many foes you beat is the score.
 */
export const STAND_RULES = {
  // Your warrior: a smart draft to this round, from the day's seed. Fights
  // are close even far ahead (round 10 beats a round-1 foe about 93% of
  // the time, a round-6 one 73%), so you start well equipped.
  startRound: 10,
  // Foe i (from 0) is a round opponent drafted to firstFoe + i * foeStep
  // rounds (rounded down), up to lastFoe.
  firstFoe: 1,
  foeStep: 0.75,
  lastFoe: 16,
  // Between fights: blood back (to 100 at most), and each wound's level
  // down by this much. Carrying the rest costs about 1.2 foes a stand
  // against healing whole (npm run sim -- stand).
  heal: { blood: 30, wounds: 1 },
  // Pieces of a beaten foe's gear on offer (one taken, free).
  spoils: 3,
  // A stand this long is won outright.
  maxFoes: 30,
  // A draw holds the pass: it counts as a foe beaten, without spoils.
  drawHolds: true,
};
