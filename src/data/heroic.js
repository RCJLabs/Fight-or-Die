/**
 * Heroic levels: harder runs, unlocked by beating the final champion. Beat
 * it at Heroic n to unlock n + 1, up to MAX_HEROIC. Each level keeps every
 * handicap below it and adds its own, so Heroic 10 has all ten.
 *
 * Each handicap is a change to the run's rules (run.js heroicRules):
 *   smartRivals    rival bots always shop and order smart
 *   startGold      gold you start with, added
 *   championLead   rounds further ahead the champions shop
 *   marketCost     added to each market tier's price
 *   rerollCost     added to a reroll's price
 *   interestMax    added to the bank's most interest
 *   finalRelics    relics more for the final champion
 *   lives          added to your lives
 *   rivalLead      rounds ahead of you the rivals shop
 *   goldPerRound   added to each round's income
 *
 * Tuned with `npm run sim -- heroic`: the crown rate falls by a few points
 * a level (README, Balance).
 */
export const MAX_HEROIC = 10;

export const HEROIC_LEVELS = [
  { level: 1, text: 'Rerolls cost 2 gold.', effect: { rerollCost: 1 } },
  { level: 2, text: 'Champions shop a round further ahead.', effect: { championLead: 1 } },
  { level: 3, text: 'You start with 7 gold, not 10.', effect: { startGold: -3 } },
  { level: 4, text: 'Market tiers cost 2 gold more.', effect: { marketCost: 2 } },
  { level: 5, text: 'Rival bots always shop smart.', effect: { smartRivals: 1 } },
  { level: 6, text: 'The bank pays at most 2 interest.', effect: { interestMax: -1 } },
  { level: 7, text: 'The final champion carries a relic more.', effect: { finalRelics: 1 } },
  { level: 8, text: 'You earn 7 gold a round, not 8.', effect: { goldPerRound: -1 } },
  { level: 9, text: 'You have 4 lives, not 5.', effect: { lives: -1 } },
  { level: 10, text: 'Rivals shop a round ahead of you.', effect: { rivalLead: 1 } },
];
