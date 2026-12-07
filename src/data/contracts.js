/**
 * Run contracts: one optional goal a run, drawn from its seed, paid in
 * mastery XP when it's met (kits.js MASTERY). godot/ui/contracts.gd checks
 * them from the run's history and action log. The UI layer only: they
 * change no rules, so they aren't in the rules stamp. A goal that forbids
 * something counts until the wins are reached: what you do after doesn't
 * undo it.
 *
 *   check  'melee'     no fight with a missile weapon before the wins
 *          'plain'     no battle order or supplies in those fights
 *          'losses'    at most `maxLosses` lives lost before the wins
 *          'streak'    `streak` wins in a row (no `wins`)
 *          'noReroll'  no market reroll before the wins (runs that keep a
 *                      log: drafted ones)
 *          'iconic'    the run ends with the wins, holding every piece of
 *                      the warrior's historical kit (WARRIORS iconicKit)
 *   wins   wins to reach
 *   xp     mastery XP it pays, recorded with the warrior (contractXp)
 */
export const CONTRACTS = [
  { id: 'cold-steel', name: 'Cold steel', check: 'melee', wins: 5, xp: 3, text: 'Win 5 fights without fighting with a missile weapon.' },
  { id: 'plain-soldiering', name: 'Plain soldiering', check: 'plain', wins: 5, xp: 3, text: 'Win 5 fights with no battle orders or supplies.' },
  { id: 'iron-will', name: 'Iron will', check: 'losses', maxLosses: 1, wins: 5, xp: 4, text: 'Win 5 fights, losing at most one life on the way.' },
  { id: 'on-a-roll', name: 'On a roll', check: 'streak', streak: 4, xp: 3, text: 'Win 4 fights in a row.' },
  { id: 'take-what-comes', name: 'Take what comes', check: 'noReroll', wins: 5, xp: 3, text: 'Win 5 fights without rerolling the market.' },
  { id: 'period-piece', name: 'Period piece', check: 'iconic', wins: 4, xp: 5, text: 'End a run of 4 or more wins holding every piece of your historical kit.' },
];
