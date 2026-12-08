/**
 * Achievements (src/data/achievements.js), checked against a run and kept
 * in the profile (src/engine/unlocks.js):
 *   achievements  for each one earned, the seed of the run where it was
 *                 (an end screen lists them); null if not known
 *   finishedWith  warriors you've finished a run as, in roster order
 *
 * The UI checks after each fight, with what the fight did, and after
 * shopping, for the build. Each check also looks at the roster, so a
 * recruit is noticed at the fight that recruits it.
 */
import { ACHIEVEMENT_RULES, ACHIEVEMENTS } from '../data/achievements.js';
import { CHAMPION_RULES } from '../data/champions.js';
import { rivalryOf } from '../data/rivalries.js';
import { UNLOCK_RULES } from '../data/unlocks.js';
import { WARRIOR_IDS } from '../data/warriors.js';
import { buildSynergies } from './fighter.js';
import { championsForRun, RULES, toBuild } from './run.js';

const R = ACHIEVEMENT_RULES;

export function isEarned(profile, id) {
  return id in profile.achievements;
}

/** How far along a counted achievement is: { have, need }, or null for the rest. */
export function achievementProgress(profile, id) {
  switch (id) {
    case 'five-banners':
      return { have: Math.min(profile.finishedWith.length, R.warriors), need: R.warriors };
    case 'full-muster':
      return { have: profile.unlocked.length, need: WARRIOR_IDS.length };
    default:
      return null;
  }
}

const lastFight = (run) => (run.history.length ? run.history[run.history.length - 1] : null);

/** Whether `id`'s goal is met now. fight: null, or the fight just recorded. */
function met(id, profile, run, fight) {
  const won = fight?.outcome === 'win';
  const done = run.status === 'won';
  switch (id) {
    case 'first-blood':
      return won;
    case 'by-a-hair':
      return won && fight.blood <= R.closeCall;
    case 'unscathed':
      return won && fight.blood >= 100 && lastFight(run)?.champion != null;
    case 'swift':
      return won && fight.ticks <= R.swiftTicks;
    case 'on-a-roll':
      return run.streak >= R.streak;
    case 'champions-bane':
      return won && lastFight(run)?.champion != null;
    case 'both-champions': {
      const loot = championsForRun(run).loot;
      const beaten = run.history.filter((h) => h.outcome === 'win' && loot.includes(h.champion)).length;
      return beaten >= CHAMPION_RULES.lootRounds.length;
    }
    case 'history-repeats':
    case 'rewrite-history': {
      // A win over a warrior yours met in history: as the side that won the
      // battle, or the side that lost it.
      const r = won ? rivalryOf(run.warriorId, lastFight(run)?.opponent) : null;
      return r != null && (r.won === run.warriorId) === (id === 'history-repeats');
    }
    case 'ten-wins':
      return done;
    case 'crowned':
      return run.crowned === true;
    case 'flawless':
      return done && run.losses === 0;
    case 'last-life':
      return done && run.lives === 1;
    case 'days-work':
      return done && run.daily != null;
    case 'five-banners':
      return profile.finishedWith.length >= R.warriors;
    case 'masterwork':
      return Object.values(run.loadout).some((e) => e != null && e.q >= 3);
    case 'matched-set':
      return buildSynergies(toBuild(run)).filter((s) => s.active).length >= R.synergies;
    case 'relic-hunter':
      return run.relics.length >= RULES.maxRelics;
    case 'rare-goods':
      // marketSince: the round the tier was bought.
      return run.market >= RULES.maxMarket && run.marketSince <= R.rareGoodsBy;
    case 'treasury':
      return run.gold >= R.treasury;
    case 'new-blood':
      return profile.unlocked.some((w) => !UNLOCK_RULES.starting.includes(w));
    case 'full-muster':
      return profile.unlocked.length >= WARRIOR_IDS.length;
    default:
      return false;
  }
}

/**
 * Checks every achievement not yet earned and records the ones now met.
 * Returns their ids, in list order.
 * @param {object|null} [fight] after a fight: { outcome, blood, ticks },
 *   your blood left and the fight's length. null after shopping.
 */
export function checkAchievements(profile, run, fight = null) {
  if (run.status === 'won' && !profile.finishedWith.includes(run.warriorId)) {
    profile.finishedWith = WARRIOR_IDS.filter((w) => w === run.warriorId || profile.finishedWith.includes(w));
  }
  const earned = [];
  for (const a of ACHIEVEMENTS) {
    if (isEarned(profile, a.id) || !met(a.id, profile, run, fight)) continue;
    profile.achievements[a.id] = String(run.seed);
    earned.push(a.id);
  }
  return earned;
}
