/**
 * Team synergies (Duo runs and Duo lobbies, src/engine/duo.js): what a
 * pair earns from both builds together. Each active one adds its mods to
 * both partners in their duels (a build's `team`: fighter.js).
 *
 *   holds   (you, partner) → bool, each { warriorId, loadout, perks,
 *           weight }: either way round, so both partners agree
 *   pairs   Old allies: warriors whose peoples fought side by side, with
 *           the history (a `note`, saying where it takes a liberty)
 */
import { ITEMS } from './items/index.js';

const has = (b, slot) => !!b.loadout[slot];
const kind = (b, k) => Object.values(b.loadout).some((e) => e && ITEMS[e.id]?.kind === k);

/** Carried weight that makes a partner the pair's hammer, and the anvil's most. */
export const TEAM_WEIGHTS = { heavy: 20, light: 12 };

export const ALLIES = [
  { pair: ['ming', 'joseon'], note: 'The Imjin War (1592–98): Ming armies marched into Korea beside Joseon troops against the Japanese invasions.' },
  { pair: ['spartan', 'persian'], note: 'Persian gold paid Sparta’s fleet in the Peloponnesian War, and Spartans led Greek mercenaries for Cyrus the Younger at Cunaxa (401 BC). The Immortals themselves were not there: a liberty.' },
  { pair: ['roman', 'gladiator'], note: 'In AD 69 Otho armed some two thousand gladiators and sent them to fight beside his legions (Tacitus, Histories 2.11).' },
  { pair: ['viking', 'varangian'], note: 'The Varangian Guard was raised from Norsemen, Harald Hardrada among them, before it took in the English after 1066.' },
  { pair: ['knight', 'landsknecht'], note: 'Maximilian I raised the Landsknechte to fight beside his men-at-arms; both served in the Imperial armies of the Italian Wars.' },
  { pair: ['mongol', 'mamluk'], note: 'Berke of the Golden Horde made common cause with the Mamluk sultan Baybars against the Ilkhanate in the 1260s, an alliance more than a shared battle line.' },
  { pair: ['highlander', 'haudenosaunee'], note: 'Highland regiments and Mohawk warriors fought on the British side in the Seven Years’ War (1756–63), after the game’s Highlander era: a liberty.' },
];

export const TEAM_SYNERGIES = [
  {
    id: 'shield-and-bow',
    name: 'Shield and bow',
    req: 'One of you carries a shield and no ranged weapon; the other, a ranged weapon.',
    effect: '+5% block, +2% defense, +3 ammunition.',
    mods: { block: 0.05, defense: 0.02, ammo: 3 },
    note: 'Archers behind a wall of shields: Egyptian, Persian, Joseon and Ming armies all paired them.',
    holds: (a, b) => {
      const wall = (x) => kind(x, 'shield') && !has(x, 'ranged');
      const bow = (x) => has(x, 'ranged');
      return (wall(a) && bow(b)) || (wall(b) && bow(a));
    },
  },
  {
    id: 'hammer-and-anvil',
    name: 'Hammer and anvil',
    req: `One of you carries ${TEAM_WEIGHTS.heavy} kg or more, the other ${TEAM_WEIGHTS.light} kg or less.`,
    effect: '+3% damage, better footwork (+1% dodge).',
    mods: { power: 0.03, mobility: 0.025 },
    note: 'Heavy troops to hold and light ones to strike: the tactic is old, the name a modern one.',
    holds: (a, b) =>
      (a.weight >= TEAM_WEIGHTS.heavy && b.weight <= TEAM_WEIGHTS.light) || (b.weight >= TEAM_WEIGHTS.heavy && a.weight <= TEAM_WEIGHTS.light),
  },
  {
    id: 'old-allies',
    name: 'Old allies',
    req: 'Your warriors’ peoples fought side by side.',
    effect: '+2% accuracy, +1% defense.',
    mods: { accuracy: 0.02, defense: 0.01 },
    note: 'See ALLIES for each pair and its history.',
    holds: (a, b) => ALLIES.some(({ pair }) => pair.includes(a.warriorId) && pair.includes(b.warriorId) && a.warriorId !== b.warriorId),
  },
];

export const TEAM_BY_ID = Object.fromEntries(TEAM_SYNERGIES.map((s) => [s.id, s]));
