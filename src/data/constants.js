/** Range bands, farthest first. Advancing = index + 1. */
export const BANDS = ['far', 'reach', 'close', 'grapple'];
export const FAR = 0;
export const REACH = 1;
export const CLOSE = 2;
export const GRAPPLE = 3;
export const BAND_LABELS = ['long range', 'polearm range', 'sword range', 'the clinch'];

export const LOCATIONS = ['head', 'torso', 'arms', 'legs'];
/** Where blows land when the attacker isn't aiming anywhere in particular. */
export const LOCATION_WEIGHTS = { head: 15, torso: 40, arms: 25, legs: 20 };
/** How much harder (or easier) each location is to hit. */
export const LOCATION_ACCURACY = { head: -0.06, torso: 0.04, arms: 0, legs: -0.02 };
/** Weight multiplier on a location the tactics say to target. */
export const TARGET_FOCUS = 2.5;

export const WEAPON_SLOTS = ['ranged', 'long', 'main', 'dagger'];
export const ARMOR_SLOTS = ['head', 'torso', 'arms', 'legs'];
export const GEAR_SLOTS = [...WEAPON_SLOTS, 'shield', ...ARMOR_SLOTS];

export const SLOT_LABELS = {
  ranged: 'Ranged',
  long: 'Polearm',
  main: 'Main weapon',
  dagger: 'Dagger',
  shield: 'Shield',
  head: 'Head',
  torso: 'Torso',
  arms: 'Arms',
  legs: 'Legs',
  perk: 'Training',
  relic: 'Relic',
};

/** Buying a duplicate upgrades the item, up to this quality (shown as stars). */
export const MAX_QUALITY = 3;
/** Per quality level above 1. */
export const QUALITY_BONUS = { power: 0.12, accuracy: 0.03, coverage: 0.04, block: 0.04 };

/**
 * Signature effects: every tier-3 weapon, armor and shield has exactly one,
 * as an item field named by `key`, so a ★ item can stand against a ★★★ one
 * of a lower tier (stars only make an item bigger). So does every tier-2
 * one whose pool has a tier-1 item for its slot, with a smaller value: the
 * full one if it needs it to stand against that item, about half if not. text: the item card's
 * line, where {pct} is the field's value as a percentage and {n} as a number.
 *   knockdown   chance a hit that does damage knocks the target down: they
 *               lose their next action, as in a net
 *   holdOff     defense with it in hand at polearm or sword range
 *   bleed       a hit that gets through adds this much bleeding a turn, for
 *               the rest of the fight (it stacks)
 *   sunder      share of the armor's stopping power a hit on it splits, for
 *               that blow and every later one there
 *   parry       defense added when guarding with it in hand
 *   firstBlow   its first blow at sword range strikes first and surer, as a
 *               trained first strike does (but not harder)
 *   proof       the first shot or arrow that would get through it is stopped:
 *               proof armor was tested by shooting at it
 *   fitted      share of its weight that doesn't count
 *   rank        defense: blows at the wearer land less
 *   steady      head blows don't stun the wearer
 *   shieldHook  share of the opponent's shield the wearer's blows get past
 */
export const SIGNATURES = [
  { key: 'knockdown', name: 'Knockdown', text: 'A hit can knock the target down ({pct}): they lose their next action.' },
  { key: 'holdOff', name: 'Hold off', text: 'In hand at polearm or sword range, blows at the wielder land {pct} less.' },
  { key: 'bleed', name: 'Bleed', text: 'A hit that gets through keeps bleeding: {n} blood a turn more, for the rest of the fight.' },
  { key: 'sunder', name: 'Sunder', text: 'A hit on armor dents or splits it: it stops {pct} less of that blow and every later one there.' },
  { key: 'parry', name: 'Parry', text: '+{pct} defense when guarding with it in hand.' },
  { key: 'firstBlow', name: 'First blow', text: 'Its first blow at sword range strikes first, and surer.' },
  { key: 'proof', name: 'Proof', text: 'Stops the first shot or arrow that would get through it.' },
  { key: 'fitted', name: 'Fitted', text: '{pct} of its weight doesn’t count.' },
  { key: 'rank', name: 'Rank', text: 'Blows at the wearer land {pct} less.' },
  { key: 'steady', name: 'Steady', text: 'Head blows don’t stun the wearer.' },
  { key: 'shieldHook', name: 'Shield hook', text: 'The wearer’s blows get past {pct} of the opponent’s shield.' },
];
/**
 * Drill: a repeatable buy in the shop, for gold with nothing better to buy.
 * Warriors with few slots or cheap pools (Zulu, Agojie, Comanche…) max out
 * their gear by about round 10 and then banked 20–50g they couldn't spend,
 * while armored pools still turned theirs into ★★★ armor: at round 15 the
 * Legionary scored 62% and the Zulu 37%. Weak for its price, so gear comes
 * first. Each level adds `mods`.
 */
export const DRILL = { cost: 5, maxLevel: 8, mods: { power: 0.02, defense: 0.015 } };
