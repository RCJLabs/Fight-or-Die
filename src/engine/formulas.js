/**
 * Combat math shared by the fight resolver (combat.js) and the AI (ai.js),
 * so the AI's expectations match what actually happens.
 *
 * `c` arguments are combatants (see createCombatant in combat.js):
 * a derived fighter `c.f` plus live state (stamina, wounds, ammo…).
 */
import { BANDS, CLOSE, GRAPPLE, LOCATIONS, REACH, LOCATION_ACCURACY, LOCATION_WEIGHTS, TARGET_FOCUS } from '../data/constants.js';
import { CHARGE } from '../data/mounts.js';

export const EXHAUSTED_BELOW = 25;
export const BLEED_PER_SEVERITY = 0.5;
export const MOVE_COST = 6;
export const RELOAD_COST = 2;
export const REGEN = { base: 4, guard: 3, recover: 10 };

export const clamp = (x, lo, hi) => Math.max(lo, Math.min(hi, x));

export const isExhausted = (c) => c.stamina < EXHAUSTED_BELOW;

/**
 * Dodge per point of footwork (mods.mobility): "better footwork" at 0.05
 * makes you 2% harder to hit.
 */
export const FOOTWORK_DODGE = 0.4;

/** How much carried weight burdens a fighter (stamina and dodge): 1, less for those trained to it. */
export const weightBurden = (f) => Math.max(0.2, 1 + f.mods.weightPenalty);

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

/**
 * Dodge from being light on your feet. Heavy armor erodes it, less for those
 * trained to carry it (weightBurden); footwork adds to it; leg wounds cut it
 * even for those in heavy armor (below zero: easier to hit than standing).
 */
export function passiveDefense(def) {
  let d = Math.max(0, 0.12 - (def.f.weight * weightBurden(def.f)) / 250) + FOOTWORK_DODGE * def.f.mods.mobility;
  d += def.f.mods.defense - def.wounds.legs * 0.06;
  if (isExhausted(def)) d -= 0.08;
  return d;
}

/**
 * Share of a shield's block that counts in melee: when guarding behind it, and
 * passively otherwise. Against missiles the full block always counts (×1.5).
 * Heavy two-handed blows mostly beat a shield: only 40% of its block counts,
 * which is why great axes and polearms were the answer to shield walls.
 */
export const SHIELD = { guard: 1, passiveMelee: 0.35, vsTwoHanded: 0.4 };

/**
 * Extra guard from a two-handed melee weapon: two hands give the leverage to
 * bind and parry, which is what fighters without a shield relied on. A
 * weapon's `parry` signature adds to it.
 */
export const PARRY = { twoHanded: 0.1 };
const parry = (ready) => (ready && !isRanged(ready) ? (ready.hands === 2 ? PARRY.twoHanded : 0) + (ready.parry ?? 0) : 0);

/**
 * A shield only helps when the weapon in hand (`ready`) is one-handed, and
 * while there's one left (`shields`, where they wear out: the holmgang).
 */
export const shieldUsable = (c, ready = c.ready) =>
  !!c.f.shield && !c.shieldFouled && c.shields !== 0 && (!ready || ready.hands === 1);

/** Shields help at every range except the clinch, where a big shield is in the way. */
export const shieldInPlay = (c, band, ready = c.ready) => shieldUsable(c, ready) && band !== GRAPPLE;

function shieldBlock(def, w, band, ready) {
  if (!shieldInPlay(def, band, ready)) return 0;
  if (isRanged(w)) return def.f.shield.block * 1.5;
  // `hooksShield`: a blade made to reach round a shield (the shotel) gets
  // past that share of its block.
  return def.f.shield.block * (w.hands === 2 ? SHIELD.vsTwoHanded : 1) * (1 - (w.hooksShield ?? 0));
}

/**
 * How much of the shield's block applies when not actively guarding.
 * Against missiles a raised shield works whatever you're doing.
 */
const passiveShare = (w) => (isRanged(w) ? 1 : SHIELD.passiveMelee);

/** Defense from what the defender is doing this tick. */
export const actionDefense = (def, w, band) => actionDefenseFor(def, w, band, def.action?.type);

/**
 * Defense from a given action type and weapon in hand: the real ones, or
 * hypothetical ones for the AI.
 */
export function actionDefenseFor(def, w, band, type, ready = def.ready) {
  const block = shieldBlock(def, w, band, ready);
  const passive = block * passiveShare(w);
  const hold = holdOff(ready, band);
  switch (type) {
    case 'guard':
      return 0.18 + block * SHIELD.guard + parry(ready) + hold;
    case 'recover':
      return -0.08 + passive + hold;
    case 'advance':
      return -0.1 + passive + hold; // walking onto a weapon
    case 'stagger':
      return -0.15;
    case 'attack':
      return -0.05 + passive + hold; // committing to a blow leaves an opening
    default:
      return passive + hold;
  }
}

/** A `holdOff` weapon in hand keeps blows off at polearm and sword range: its length holds them at the end of it. */
const holdOff = (ready, band) => (ready?.holdOff && (band === REACH || band === CLOSE) ? ready.holdOff : 0);

/** Wounded arms hit weaker; so do wounded legs, which can't put weight behind a blow. */
export const powerMult = (att) =>
  (1 + att.f.mods.power) * (1 - 0.12 * att.wounds.arms) * (1 - 0.1 * att.wounds.legs) * (isExhausted(att) ? 0.8 : 1);

/** Obsidian and other brittle edges lose sharpness on metal armor (1 = pristine). */
export const edgeOf = (c, w) => c.edge?.[w.id] ?? 1;
export const MIN_EDGE = 0.5;

/**
 * Getting inside, both ways.
 *   slip  A long weapon's blow at polearm range that misses leaves its point
 *         out of line: this often, the defender steps past it to sword
 *         range, if they'd rather fight there and weren't moving anyway.
 *   stop  A blow that lands stops this share of rushes from sword range
 *         into the clinch: a ready blade keeps a man at its length.
 * So fights reach sword range, where main weapons work, and a fighter
 * without one can't slip straight through it into the clinch.
 */
export const CLOSING = { slip: 0.5, stop: 0.3 };

/** Bonus for attacking right after guarding. Gives the patient tempo a payoff. */
export const RIPOSTE = { accuracy: 0.12, power: 1.15 };
/** What the AI counts a tangled, thrown or knocked-down (staggered) opponent as worth, in damage. */
export const ENTANGLE_VALUE = 12;
/**
 * What the AI counts a bleeding wound (`bleed`) as worth, in turns of its
 * extra bleeding. Fights are short, and counting more makes it chase
 * bleeding cuts it should leave: at 4 the kampilan's bleeding cost the Moro
 * 8 points of win rate in drafted builds, at 1 it gains 2.
 */
export const BLEED_TURNS = 1;

/**
 * The clinch, where armored men wrestled and went for the gaps with a dagger.
 *   gap    added chance that a thrust in the clinch finds a gap in armor
 *   throw  chance that a blow landed in the clinch throws the opponent: they
 *          lose their next action, as in a net. Wrestling adds to it
 *          (mods.takedown).
 */
export const CLINCH = { gap: 0.2, throw: 0.15 };
export const throwChance = (att) => CLINCH.throw + att.f.mods.takedown;

/** Chance a thrust that would hit armor finds a gap instead. */
export const gapChance = (att, w, band) =>
  Math.min(0.8, 0.15 + (w.gapFinding ?? 0) + att.f.mods.gapFinding + (band === GRAPPLE ? CLINCH.gap : 0));

export const reduction = (w, type, armor) => armor.material[type] * (1 - (w.penetration ?? 0));

/**
 * Share of the armor at `loc` a blow with `w` leaves standing: less what
 * `sunder` blows have split (wear), and, if `w` is one, what this blow splits.
 */
export const armorLeft = (def, w, loc) => 1 - Math.min(1, (def.wear?.[loc] ?? 0) + (w.sunder ?? 0));

/** Expected fraction of damage that gets past the armor at `loc`. */
export function passThrough(att, def, w, type, loc, band) {
  const armor = def.f.armor[loc];
  if (!armor) return 1;
  const cov = armor.coverage * (1 - (type === 'thrust' ? gapChance(att, w, band) : 0));
  return cov * (1 - reduction(w, type, armor) * armorLeft(def, w, loc)) + (1 - cov);
}

/** Pick the attack mode (cut/thrust/blunt) that does the most against this location's armor. */
export function bestAttack(att, def, w, loc, band) {
  let best = null;
  let bestExp = -1;
  for (const a of w.attacks) {
    const exp = a.power * passThrough(att, def, w, a.type, loc, band);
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

/** Shots left across all of a fighter's missile weapons. */
export const shotsLeft = (c) => Object.values(c.ammo).reduce((s, n) => s + Math.max(0, n), 0);

export const mobility = (c) => c.f.baseMobility - 0.15 * c.wounds.legs - (isExhausted(c) ? 0.15 : 0);

/** Opposite moves: chance the one closing in wins the footwork contest. */
export const pursuitChance = (adv, ret) => clamp(0.55 + (mobility(adv) - mobility(ret)), 0.15, 0.9);

/** Backing out of the clinch against someone who's holding on. */
export const escapeChance = (mover, holder) =>
  clamp(0.45 + (mobility(mover) - mobility(holder)) * 0.5 + mover.f.mods.grapple - holder.f.mods.grapple, 0.15, 0.85);

/** A disabled leg makes even an uncontested step unreliable. */
export const stepChance = (c) => (c.wounds.legs >= 3 ? 0.35 : 1);

/** Global scale on weapon stamina costs. At 1.0 almost nobody tired in a ~13-tick fight. */
export const ATTACK_COST_MULT = 1.5;
export const attackCost = (c, w) => w.stamina * ATTACK_COST_MULT * c.f.weightMult;
export const moveCost = (c) => MOVE_COST * c.f.weightMult;

/**
 * Expected damage per tick if `att` attacks `def` with `w` at `band`.
 * By default the defender is doing nothing in particular; the AI can ask
 * "what if they guard" (`defAction`) or "what if this is a riposte".
 */
export function expectedDamage(att, def, w, band, { defAction, defReady = def.ready, riposte = false } = {}) {
  if (!canUse(att, w, band)) return 0;
  const eff = weaponEff(w, band);
  const entries = locationEntries(att.tactics.target);
  const total = entries.reduce((s, [, wt]) => s + wt, 0);
  const defense =
    passiveDefense(def) + actionDefenseFor(def, w, band, defAction, defReady) - (riposte ? RIPOSTE.accuracy : 0);
  let exp = 0;
  let hitAvg = 0;
  for (const [loc, wt] of entries) {
    const hit = clamp(accuracy(att, w, band, loc) - defense, 0.05, 0.95);
    exp += (wt / total) * hit * bestAttack(att, def, w, loc, band).exp;
    hitAvg += (wt / total) * hit;
  }
  exp *= eff * powerMult(att) * edgeOf(att, w) * (riposte ? RIPOSTE.power : 1);
  if (w.entangles) exp += hitAvg * eff * w.entangles * ENTANGLE_VALUE;
  if (w.knockdown) exp += hitAvg * eff * w.knockdown * ENTANGLE_VALUE;
  if (w.bleed) exp += hitAvg * eff * w.bleed * BLEED_TURNS;
  if (band === GRAPPLE) exp += hitAvg * throwChance(att) * ENTANGLE_VALUE;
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

/**
 * Horses (data/mounts.js): where a charge with `w` ends (polearm range with
 * a polearm, sword range with a main weapon), whether it can be made from
 * `band`, and its blow's bonus on this rider's horse.
 */
export const chargeBand = (w) => (w.slot === 'long' ? REACH : CLOSE);
export const canCharge = (w, band) => !isRanged(w) && (w.slot === 'long' || w.slot === 'main') && chargeBand(w) > band;
export function chargeBonus(c, w) {
  const base = CHARGE[w.slot === 'long' ? 'long' : 'main'];
  const h = c.mount;
  return { power: base.power * (h.power ?? 1), accuracy: base.accuracy + (h.accuracy ?? 0), knockdown: base.knockdown + (h.knockdown ?? 0) };
}
/** The chance a foot fighter stops a charge: standing with a polearm ready, readier on guard. */
export function braceChance(c, rider = null) {
  const type = c.action?.type;
  if (c.mount || !c.ready || type === 'advance' || type === 'retreat' || type === 'stagger' || type === 'charge') return 0;
  if (c.ready.slot !== 'long' || isRanged(c.ready)) return 0;
  const p = type === 'guard' ? CHARGE.brace.guard : CHARGE.brace.stand;
  return p > 0 ? Math.max(0, p + (rider?.brace ?? 0)) : 0;
}
