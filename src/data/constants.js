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
 * Drill: a repeatable buy in the shop, for gold with nothing better to buy.
 * Warriors with few slots or cheap pools (Zulu, Agojie, Comanche…) max out
 * their gear by about round 10 and then banked 20–50g they couldn't spend,
 * while armored pools still turned theirs into ★★★ armor: at round 15 the
 * Legionary scored 62% and the Zulu 37%. Weak for its price, so gear comes
 * first. Each level adds `mods`.
 */
export const DRILL = { cost: 5, maxLevel: 8, mods: { power: 0.02, defense: 0.015 } };
