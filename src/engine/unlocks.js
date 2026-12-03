/**
 * Your roster across runs: the warriors you can draft (UNLOCK_RULES in
 * src/data/unlocks.js). You start with a few and recruit the rest by
 * beating them in fights.
 *
 * The profile is plain JSON like the run, saved by the UI:
 *   unlocked     warriors you can draft, in roster order
 *   wins         wins over each warrior not yet recruited
 *   recruitedIn  for each warrior you recruited, the seed of the run
 *                where you did (an end screen lists them)
 *   achievements, finishedWith  see src/engine/achievements.js
 */
import { ACHIEVEMENT_IDS } from '../data/achievements.js';
import { UNLOCK_RULES } from '../data/unlocks.js';
import { WARRIOR_IDS } from '../data/warriors.js';

export function createProfile() {
  return {
    version: 1,
    unlocked: WARRIOR_IDS.filter((w) => UNLOCK_RULES.starting.includes(w)),
    wins: {},
    recruitedIn: {},
    achievements: {},
    finishedWith: [],
  };
}

/** A saved profile made safe to use: unknown warriors dropped, the starting roster always in. Anything unreadable starts over. */
export function migrateProfile(p) {
  if (!p || typeof p !== 'object' || p.version !== 1 || !Array.isArray(p.unlocked)) return createProfile();
  const had = new Set(p.unlocked);
  const wins = {};
  for (const w of WARRIOR_IDS) if (!had.has(w) && Number(p.wins?.[w]) > 0) wins[w] = Math.floor(Number(p.wins[w]));
  const recruitedIn = {};
  for (const w of WARRIOR_IDS) if (had.has(w) && p.recruitedIn?.[w] != null) recruitedIn[w] = String(p.recruitedIn[w]);
  // Older profiles have neither: nothing earned yet.
  const achievements = {};
  const a = p.achievements && typeof p.achievements === 'object' ? p.achievements : {};
  for (const id of ACHIEVEMENT_IDS) if (id in a) achievements[id] = a[id] == null ? null : String(a[id]);
  const finished = new Set(Array.isArray(p.finishedWith) ? p.finishedWith : []);
  return {
    version: 1,
    unlocked: WARRIOR_IDS.filter((w) => had.has(w) || UNLOCK_RULES.starting.includes(w)),
    wins,
    recruitedIn,
    achievements,
    finishedWith: WARRIOR_IDS.filter((w) => finished.has(w)),
  };
}

export function isUnlocked(profile, warriorId) {
  return profile.unlocked.includes(warriorId);
}

/** Warriors still to recruit, in roster order. */
export function lockedIds(profile) {
  return WARRIOR_IDS.filter((w) => !profile.unlocked.includes(w));
}

/** How close a warrior is to joining: { wins, need, recruited }. */
export function recruitProgress(profile, warriorId) {
  const recruited = isUnlocked(profile, warriorId);
  return { wins: recruited ? UNLOCK_RULES.winsToRecruit : (profile.wins[warriorId] ?? 0), need: UNLOCK_RULES.winsToRecruit, recruited };
}

/**
 * Records a fight against `opponentId` (a rival's or a champion's
 * warrior). A win over a warrior you haven't recruited counts towards it.
 * Returns the warrior this fight recruited, or null.
 * @param {string|null} [seed] the run's seed, kept in recruitedIn
 */
export function recordFight(profile, opponentId, outcome, seed = null) {
  if (outcome !== 'win' || !WARRIOR_IDS.includes(opponentId) || isUnlocked(profile, opponentId)) return null;
  const wins = (profile.wins[opponentId] ?? 0) + 1;
  if (wins < UNLOCK_RULES.winsToRecruit) {
    profile.wins[opponentId] = wins;
    return null;
  }
  delete profile.wins[opponentId];
  profile.unlocked = WARRIOR_IDS.filter((w) => w === opponentId || profile.unlocked.includes(w));
  if (seed != null) profile.recruitedIn[opponentId] = String(seed);
  return opponentId;
}
