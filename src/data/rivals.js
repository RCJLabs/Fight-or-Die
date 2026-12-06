/**
 * Your rivals in a run's lobby: each bot has a name and a style, the way it
 * shops and fights (src/engine/bot.js). A rival who beats you twice in a
 * run becomes your nemesis and comes back in later runs (lobby.js
 * createDraft, the client's profile).
 *
 * A rival's style comes from its seat's rng: first the old smart-or-random
 * draw (BOT_RULES.smartShare), so the same rivals shop at random as before,
 * then one of the smart styles by weight. Heroic levels with smartRivals
 * turn a wildcard into a steady one.
 *
 * Style fields (all optional; a smart style without them shops as
 * BOT_RULES says):
 *   personality  'smart' or 'random' (bot.js)
 *   weight       how often a smart rival has this style
 *   bank         share of the interest cap kept banked (BOT_RULES.bank)
 *   spendFrom    round it spends the bank down (BOT_RULES.spendFrom)
 *   openRounds   rounds it spends freely at the start (BOT_RULES.openRounds)
 *   rerolls      rerolls a round (BOT_RULES.rerolls)
 *   gearBias     { armor, weapon }: how much more a gain in those slots is worth
 *   tactics      tactics it always sets, over its random ones
 */
export const RIVAL_STYLES = {
  steady: {
    id: 'steady',
    name: 'Steady',
    personality: 'smart',
    weight: 2,
    desc: 'Banks for interest and buys what’s worth the gold.',
  },
  hoarder: {
    id: 'hoarder',
    name: 'Hoarder',
    personality: 'smart',
    weight: 1,
    bank: 1,
    openRounds: 2,
    spendFrom: 11,
    rerolls: 1,
    desc: 'Saves hard and spends late: thin early, dangerous late.',
  },
  gambler: {
    id: 'gambler',
    name: 'Gambler',
    personality: 'smart',
    weight: 1,
    bank: 0,
    rerolls: 4,
    desc: 'Never saves: rerolls for strong gear now, and runs short later.',
  },
  turtle: {
    id: 'turtle',
    name: 'Turtle',
    personality: 'smart',
    weight: 1,
    gearBias: { armor: 1.6 },
    tactics: { tempo: 'patient' },
    desc: 'Armor first, and waits for you to come.',
  },
  brawler: {
    id: 'brawler',
    name: 'Brawler',
    personality: 'smart',
    weight: 1,
    gearBias: { weapon: 1.6 },
    tactics: { range: 'press', tempo: 'relentless' },
    desc: 'Weapons first, and goes straight at you.',
  },
  wildcard: {
    id: 'wildcard',
    name: 'Wildcard',
    personality: 'random',
    weight: 0,
    desc: 'Buys whatever catches the eye.',
  },
};

export const RIVAL_STYLE_IDS = Object.keys(RIVAL_STYLES);

/**
 * Rivals' names, drawn without repeats for a lobby. Handles, not historical
 * people: they're the other players at the table.
 */
export const RIVAL_NAMES = [
  'Aldo', 'Brann', 'Cato', 'Dagny', 'Edda', 'Fenn', 'Gisla', 'Halvard', 'Ines', 'Jorund',
  'Kasimir', 'Lio', 'Mabyn', 'Nok', 'Orrin', 'Petra', 'Quill', 'Runa', 'Saba', 'Tamsin',
  'Ulla', 'Vasco', 'Wren', 'Ximena', 'Yara', 'Zeno', 'Ash', 'Bex', 'Corvin', 'Dov',
  'Elo', 'Fara', 'Gage', 'Hana', 'Ivo', 'Juno', 'Kit', 'Lark', 'Milo', 'Nell',
];

/**
 * Nemeses (lobby.js createDraft): a rival who beat you `beats` times in one
 * run comes back in your next runs, shopping `lead` rounds ahead of the
 * others, until you beat them.
 */
export const NEMESIS_RULES = {
  beats: 2,
  lead: 1,
  /** The rival seat they take, in the order you meet them (0 = round 1): the third, round 3. */
  seat: 2,
  /** The longest name a nemesis may carry (a claim's, verify.js). */
  maxName: 24,
};
