/**
 * Achievements: goals across runs (src/engine/achievements.js), kept in the
 * profile with your roster (src/engine/unlocks.js). Each is earned once,
 * in the run where it first happens, the daily challenge included.
 *
 * group: the heading it's listed under. The thresholds are in
 * ACHIEVEMENT_RULES; `npm run sim -- achievements` shows how often bot
 * players earn each one.
 */
export const ACHIEVEMENT_RULES = {
  /** By a hair: win with this much blood left, or less. */
  closeCall: 10,
  /** Swift: win in this many ticks, or fewer. */
  swiftTicks: 2,
  /** Rare goods: buy the top market tier by this round. */
  rareGoodsBy: 5,
  /** On a roll: this many wins in a row. */
  streak: 5,
  /**
   * Matched set: this many synergies active at once. Only some warriors
   * can reach four (the Spartan, Jaguar Warrior, Knight and Viking among
   * them); finding out which is part of it.
   */
  synergies: 4,
  /** Treasury: hold this much gold at once. */
  treasury: 30,
  /** Five banners: finish runs as this many different warriors. */
  warriors: 5,
};

export const ACHIEVEMENT_GROUPS = [
  { id: 'fights', name: 'Fights' },
  { id: 'runs', name: 'Runs' },
  { id: 'builds', name: 'Builds' },
  { id: 'roster', name: 'Roster' },
];

const R = ACHIEVEMENT_RULES;

export const ACHIEVEMENTS = [
  { id: 'first-blood', group: 'fights', name: 'First blood', desc: 'Win a fight.' },
  { id: 'by-a-hair', group: 'fights', name: 'By a hair', desc: `Win a fight with ${R.closeCall} blood or less left.` },
  { id: 'swift', group: 'fights', name: 'Swift', desc: `Win a fight in ${R.swiftTicks} ticks or fewer.` },
  { id: 'on-a-roll', group: 'fights', name: 'On a roll', desc: `Win ${R.streak} fights in a row.` },
  { id: 'champions-bane', group: 'fights', name: 'Champion’s bane', desc: 'Beat a champion.' },
  { id: 'unscathed', group: 'fights', name: 'Unscathed', desc: 'Beat a champion without losing any blood.' },
  { id: 'both-champions', group: 'fights', name: 'Twice the spoils', desc: 'Beat both loot champions in one run.' },
  // Real rivalries (src/data/rivalries.js): warriors whose peoples met in battle.
  { id: 'history-repeats', group: 'fights', name: 'History repeats', desc: 'Win a real rivalry, two warriors who met in battle, as the side that won that day.' },
  { id: 'rewrite-history', group: 'fights', name: 'Rewrite history', desc: 'Win a real rivalry, two warriors who met in battle, as the side that lost that day.' },
  { id: 'ten-wins', group: 'runs', name: 'Ten victories', desc: 'Finish a run.' },
  { id: 'crowned', group: 'runs', name: 'Crowned', desc: 'Beat the final champion.' },
  { id: 'flawless', group: 'runs', name: 'Flawless', desc: 'Finish a run without losing a fight.' },
  { id: 'last-life', group: 'runs', name: 'Last life', desc: 'Finish a run with one life left.' },
  { id: 'days-work', group: 'runs', name: 'A day’s work', desc: 'Finish a daily challenge.' },
  { id: 'five-banners', group: 'runs', name: 'Five banners', desc: `Finish runs as ${R.warriors} different warriors.` },
  { id: 'masterwork', group: 'builds', name: 'Masterwork', desc: 'Own a ★★★ item.' },
  { id: 'matched-set', group: 'builds', name: 'Matched set', desc: `Have ${R.synergies} synergies active at once.` },
  { id: 'relic-hunter', group: 'builds', name: 'Relic hunter', desc: 'Fill all your relic slots.' },
  { id: 'rare-goods', group: 'builds', name: 'Rare goods', desc: `Reach the top market tier by round ${R.rareGoodsBy}.` },
  { id: 'treasury', group: 'builds', name: 'Treasury', desc: `Hold ${R.treasury} gold.` },
  { id: 'new-blood', group: 'roster', name: 'New blood', desc: 'Recruit a warrior.' },
  { id: 'full-muster', group: 'roster', name: 'Full muster', desc: 'Recruit every warrior.' },
];

export const ACHIEVEMENT_IDS = ACHIEVEMENTS.map((a) => a.id);
