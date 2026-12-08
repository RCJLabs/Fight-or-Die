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
 *   custom       every round is fought by this duel custom (data/customs.js)
 *   era          an era draft (data/eras.js): only that era's warriors are
 *                drafted, as rivals and champions too; any is yours to pick
 *
 * Fights stay deterministic: a mutator acts through the builds the run
 * makes, the battlefield it fights on and the custom it fights by, all of
 * which fight codes carry.
 *
 * dailyFrom: the first day the daily challenge can draw it (dailyMutator),
 * so a mutator added later doesn't change the days before.
 */
import { CUSTOMS } from './customs.js';
import { ERAS, ERA_IDS } from './eras.js';
import { WARRIORS } from './warriors.js';

/** "A, B and C". */
const listed = (names) => (names.length > 1 ? `${names.slice(0, -1).join(', ')} and ${names.at(-1)}` : names.join(''));

/** An era draft's twist (data/eras.js). */
const eraTwist = (era) => ({
  id: `era-${era}`,
  name: ERAS[era].name,
  desc: `An era draft: only ${listed(ERAS[era].warriors.map((w) => WARRIORS[w].name))} are drafted, and the rivals and champions come from them. Any of them is yours to pick, recruited or not.`,
  effect: { era },
  note: ERAS[era].note,
  dailyFrom: '2026-12-31',
});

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
  trial: {
    id: 'trial',
    name: 'Trial by combat',
    desc: `Every fight is a trial by combat: a fighter brought to ${CUSTOMS.trial.yieldAt} blood or less yields, and loses, instead of fighting on.`,
    effect: { custom: 'trial' },
    note: 'Medieval courts let God judge a case by combat. A loser who yielded cried “craven” and was branded infamous. The right was last claimed in England in 1818, and abolished the next year.',
    dailyFrom: '2026-12-08',
  },
  'first-blood': {
    id: 'first-blood',
    name: 'To first blood',
    desc: 'Every fight is fought to first blood: a fighter whose arm or leg is badly enough wounded to be put out of use loses. A wound that bad to the head or body still kills.',
    effect: { custom: 'first-blood' },
    note: 'Many duels of honor were fought only to first blood, au premier sang: once one man was wounded too badly to fight on equal terms, the seconds stopped the fight, and honor was satisfied.',
    dailyFrom: '2026-12-08',
  },
  holmgang: {
    id: 'holmgang',
    name: 'Holmgang',
    desc: `Every fight is a holmgang: no one gives ground. Once the fight closes in, neither can step back out of that range, though a clinch can still be broken. Everyone with a shield has ${CUSTOMS.holmgang.shields}, and a shield splits under the blows it stops.`,
    effect: { custom: 'holmgang' },
    note: 'The Norse holmgang was a duel by law, fought on a cloak pegged to the ground. Each man had three shields to be hewn apart in turn, and to step off the cloak was to give ground. Iceland outlawed it in the early 1000s.',
    dailyFrom: '2026-12-15',
  },
  munus: {
    id: 'munus',
    name: 'Munus',
    desc: `Every fight is a munus, before a crowd that loves bold, bloody fighting: blood drawn and blows swung up close win its favor, and stepping back or guarding loses it. A fighter brought to ${CUSTOMS.munus.appealAt} blood or less appeals for mercy. With the crowd’s favor at ${CUSTOMS.munus.missio} or more they are spared (missio), and a loss spared costs no life; without it, they die.`,
    effect: { custom: 'munus' },
    note: 'A munus was a gladiator show. A beaten man raised a finger to appeal; the crowd cried “Mitte!” (let him go) or “Iugula!” (kill him), and the giver of the games decided. Most were spared.',
    dailyFrom: '2026-12-22',
  },
  ...Object.fromEntries(ERA_IDS.map((era) => [`era-${era}`, eraTwist(era)])),
};

export const MUTATOR_IDS = Object.keys(MUTATORS);

/** The first day the daily challenge rolls a mutator; days before kept their rules. */
export const DAILY_MUTATORS_FROM = '2026-12-07';

/**
 * From this day the daily deals its mutators like a deck: each one once in
 * every run of as many days as there are, shuffled anew each time
 * (dailyMutator). The days before drew one at random each day. A mutator
 * that joins later starts the deals over on its dailyFrom, with it in.
 */
export const DAILY_DECK_FROM = '2026-12-08';
