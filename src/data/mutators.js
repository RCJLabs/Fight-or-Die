/**
 * Run mutators: a twist on a whole run's rules. The daily challenge rolls
 * one (dailyMutator in src/engine/run.js), and you can pick one for a run
 * of your own in the draft. The rival bots and the champions play by it
 * too (bot.js), so it changes the run, not just your side of it.
 *
 * Each changes the run's rules (run.js mutatorRules):
 *   arena        every round is fought on this battlefield (data/arenas.js),
 *                round 1 included
 *   quality      the stars gear comes with: the starting kit and every
 *                piece bought new (an upgrade still adds one)
 *   noSlots      gear slots left empty at the start and never in the shop
 *   startRanged  start with the culture's first ranged weapon if the kit
 *                has none
 *   slotWeight   how much more often the shop offers gear for a slot
 *   winGold      gold more for each win
 *   noInterest   the bank pays no interest
 *
 * Fights stay deterministic: a mutator acts through the builds the run
 * makes and the battlefield it fights on, both of which fight codes carry.
 */
export const MUTATORS = {
  'blood-moon': {
    id: 'blood-moon',
    name: 'Blood moon',
    desc: 'Every fight is under a blood moon: wounds bleed three times as fast.',
    effect: { arena: 'blood-moon' },
    note: 'A lunar eclipse turns the moon red. Many cultures read it as an omen of bloodshed; the game makes it one.',
  },
  veterans: {
    id: 'veterans',
    name: 'Veterans',
    desc: 'Everyone’s gear starts at ★★, and gear bought new comes at ★★.',
    effect: { quality: 2 },
    note: 'Seasoned fighters kept their best gear in good repair, refitted from campaign to campaign.',
  },
  unarmored: {
    id: 'unarmored',
    name: 'Unarmored',
    desc: 'No armor: helmets, body armor, arm and leg protection are gone and never for sale. Shields stay.',
    effect: { noSlots: ['head', 'torso', 'arms', 'legs'] },
    note: 'Ritual combats and some duels were fought without armor, the skill of the fighters laid bare.',
  },
  missiles: {
    id: 'missiles',
    name: 'Missile duel',
    desc: 'Everyone starts with a ranged weapon, ranged weapons carry 4 more shots and hit 5% more often, and the shop offers them three times as often.',
    effect: { arena: 'volley', startRanged: true, slotWeight: { ranged: 3 } },
    note: 'Many battles opened with an exchange of missiles, and some never went further: skirmishers kept their distance.',
  },
  plunder: {
    id: 'plunder',
    name: 'Plunder',
    desc: 'Each win pays 2 gold more, but the bank pays no interest.',
    effect: { winGold: 2, noInterest: true },
    note: 'Soldiers who lived on plunder had every reason to fight and none to save.',
  },
};

export const MUTATOR_IDS = Object.keys(MUTATORS);

/** The first day the daily challenge rolls a mutator; days before kept their rules. */
export const DAILY_MUTATORS_FROM = '2026-12-07';
