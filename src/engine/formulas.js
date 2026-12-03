/**
 * Combat math shared by the fight resolver (combat.js) and the AI (ai.js),
 * so the AI's expectations match what actually happens.
 *
 * `c` arguments are combatants (see createCombatant in combat.js):
 * a derived fighter `c.f` plus live state (stamina, wounds, ammo…).
 */
import { BANDS, GRAPPLE, LOCATIONS, LOCATION_ACCURACY, LOCATION_WEIGHTS, TARGET_FOCUS } from '../data/constants.js';

export const EXHAUSTED_BELOW = 25;
export const BLEED_PER_SEVERITY = 0.5;
export const MOVE_COST = 6;
export const RELOAD_COST = 2;
export const REGEN = { base: 4, guard: 3, recover: 10 };

export const clamp = (x, lo, hi) => Math.max(lo, Math.min(hi, x));

export const isExhausted = (c) => c.stamina < EXHAUSTED_BELOW;

export const weaponEff = (w, band) => w.bands[BANDS[band]] ?? 0;

export const isRanged = (w) => w.slot === 'ranged';

export function canUse(c, w, band) {
  if (weaponEff(w, band) <= 0) return false;
  if (isRanged(w) && (c.ammo[w.id] ?? 0) <= 0) return false;
  return true;
}

/** Attacker's hit chance before the defender's defense is subtracted. */
export function accuracy(att, w, band, loc) {
  let acc = w.accuracy * (0.5 + 0.5 * weaponEff(w, band)) + att.f.mods.accuracy;
  if (isRanged(w)) acc += att.f.mods.rangedAccuracy;
  if (band === GRAPPLE) acc += att.f.mods.grapple;
  acc -= att.wounds.arms * 0.08;
  if (isExhausted(att)) acc -= 0.12;
  if (loc) acc += LOCATION_ACCURACY[loc];
  return acc;
}

/** Dodge from being light on your feet. Heavy armor and leg wounds erode it. */
export function passiveDefense(def) {
  let d = Math.max(0, 0.12 - def.f.weight / 250 - def.wounds.legs * 0.04) + def.f.mods.defense;
  if (isExhausted(def)) d -= 0.08;
  return d;
}

/** A shield only helps when the weapon in hand is one-handed. */
export const shieldUsable = (c) => !!c.f.shield && !c.shieldFouled && (!c.ready || c.ready.hands === 1);

/** Shields help at every range except the clinch, where a big shield is in the way. */
export const shieldInPlay = (c, band) => shieldUsable(c) && band !== GRAPPLE;

function shieldBlock(def, w, band) {
  if (!shieldInPlay(def, band)) return 0;
  return def.f.shield.block * (isRanged(w) ? 1.5 : 1);
}

/**
 * How much of the shield's block applies when not actively guarding.
 * Against missiles a raised shield works whatever you're doing.
 */
const passiveShare = (w) => (isRanged(w) ? 1 : 0.35);

/** Defense from what the defender is doing this tick. */
export function actionDefense(def, w, band) {
  const block = shieldBlock(def, w, band);
  const passive = block * passiveShare(w);
  switch (def.action?.type) {
    case 'guard':
      return 0.18 + block;
    case 'recover':
      return -0.08 + passive;
    case 'advance':
      return -0.1 + passive; // walking onto a weapon
    case 'stagger':
      return -0.15;
    case 'attack':
      return -0.05 + passive; // committing to a blow leaves an opening
    default:
      return passive;
  }
}

export const powerMult = (att) =>
  (1 + att.f.mods.power) * (1 - 0.12 * att.wounds.arms) * (isExhausted(att) ? 0.8 : 1);

/** Obsidian and other brittle edges lose sharpness on metal armor (1 = pristine). */
export const edgeOf = (c, w) => c.edge?.[w.id] ?? 1;
export const MIN_EDGE = 0.5;

/** Bonus for attacking right after guarding. Gives the patient tempo a payoff. */
export const RIPOSTE = { accuracy: 0.12, power: 1.15 };

/** Chance a thrust that would hit armor finds a gap instead. */
export const gapChance = (att, w) => Math.min(0.8, 0.15 + (w.gapFinding ?? 0) + att.f.mods.gapFinding);

export const reduction = (w, type, armor) => armor.material[type] * (1 - (w.penetration ?? 0));

/** Expected fraction of damage that gets past the armor at `loc`. */
export function passThrough(att, def, w, type, loc) {
  const armor = def.f.armor[loc];
  if (!armor) return 1;
  const cov = armor.coverage * (1 - (type === 'thrust' ? gapChance(att, w) : 0));
  return cov * (1 - reduction(w, type, armor)) + (1 - cov);
}

/** Pick the attack mode (cut/thrust/blunt) that does the most against this location's armor. */
export function bestAttack(att, def, w, loc) {
  let best = null;
  let bestExp = -1;
  for (const a of w.attacks) {
    const exp = a.power * passThrough(att, def, w, a.type, loc);
    if (exp > bestExp) {
      best = a;
      bestExp = exp;
    }
  }
  return { attack: best, exp: bestExp };
}

export function locationEntries(target) {
  return LOCATIONS.map((l) => [l, LOCATION_WEIGHTS[l] * (target === l ? TARGET_FOCUS : 1)]);
}

/** How bad a single blow is, for the log text only. */
export const severity = (dmg) => (dmg < 6 ? 0 : dmg < 14 ? 1 : dmg < 24 ? 2 : 3);

/**
 * Wound level (0–3) at a location comes from *cumulative* damage there, so a
 * string of chips off plate adds up slowly while one heavy blow to bare skin
 * is immediately serious. Level 3 to the head or torso is lethal; to arms or
 * legs it disables the limb.
 */
export const WOUND_THRESHOLDS = {
  head: [8, 18, 30],
  torso: [12, 26, 42],
  arms: [10, 22, 34],
  legs: [10, 22, 34],
};

export function woundLevel(loc, totalDamage) {
  let level = 0;
  for (const th of WOUND_THRESHOLDS[loc]) if (totalDamage >= th) level++;
  return level;
}

export const mobility = (c) => c.f.baseMobility - 0.15 * c.wounds.legs - (isExhausted(c) ? 0.15 : 0);

/** Global scale on weapon stamina costs. At 1.0 almost nobody tired in a ~13-tick fight. */
export const ATTACK_COST_MULT = 1.5;
export const attackCost = (c, w) => w.stamina * ATTACK_COST_MULT * c.f.weightMult;
export const moveCost = (c) => MOVE_COST * c.f.weightMult;

/**
 * Expected damage per tick if `att` attacks `def` with `w` at `band`,
 * ignoring what the defender chooses to do. Used by the AI to pick ranges and weapons.
 */
export function expectedDamage(att, def, w, band) {
  if (!canUse(att, w, band)) return 0;
  const eff = weaponEff(w, band);
  const entries = locationEntries(att.f.tactics.target);
  const total = entries.reduce((s, [, wt]) => s + wt, 0);
  const defense = passiveDefense(def) + shieldBlock(def, w, band) * passiveShare(w);
  let exp = 0;
  for (const [loc, wt] of entries) {
    const hit = clamp(accuracy(att, w, band, loc) - defense, 0.05, 0.95);
    exp += (wt / total) * hit * bestAttack(att, def, w, loc).exp;
  }
  exp *= eff * powerMult(att) * edgeOf(att, w);
  if (isRanged(w)) {
    exp /= 1 + (w.reload ?? 0);
    exp *= 1 - (w.misfire ?? 0);
  }
  return exp;
}

/** Best usable weapon at a band, or null. */
export function bestWeapon(att, def, band) {
  let best = null;
  for (const w of att.f.weapons) {
    const exp = expectedDamage(att, def, w, band);
    if (exp > 0 && (!best || exp > best.exp)) best = { w, exp };
  }
  return best;
}
