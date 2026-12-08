/**
 * Fighter AI. Both sides use it. The player influences it only through
 * tactics (range preference, target, tempo).
 *
 * Each tick:
 *  1. Movement. Is a better range worth the attacks given up walking there,
 *     allowing for the chance the opponent contests the move, and for where
 *     the opponent would take the fight from there?
 *  2. Otherwise attack, guard or recover, whichever is worth most this tick,
 *     measured in damage: damage dealt, minus damage taken (weighted by the
 *     tempo's risk), plus the riposte a guard sets up, minus the cost of
 *     stamina dropping below the tempo's reserve.
 *
 * The opponent's action is predicted from which way they want to move and
 * from their habits: how often they've attacked when they could. That's what
 * makes guarding pay against someone who always swings, and not against
 * someone who waits.
 */
import { BANDS, GRAPPLE } from '../data/constants.js';
import { CHARGE } from '../data/mounts.js';
import * as F from './formulas.js';

const RANGE_BIAS = 1.5;
/**
 * Penalty for standing where you can't hurt them at all. Without it, two
 * cautious fighters with no ranged weapons would stare at each other until time runs out.
 */
const NO_OFFENSE_PENALTY = 2.5;

/**
 * Tuning knobs. tools/ai-lab.js sweeps them by giving a combatant its own
 * copy (`combatant.tuning`); the game itself never changes them.
 */
export const AI_TUNING = {
  /** How much the opponent's threat at a range counts against it when choosing where to fight. */
  caution: { patient: 0.7, balanced: 0.6, relentless: 0.5 },
  /** Ticks a better range is expected to keep paying off once you get there. */
  horizon: 2,
  /**
   * How much each range's score allows for the opponent's likely next step
   * from there. Without it, sword range looked safe against a fighter with
   * only a dagger, who steps from it straight into the clinch.
   */
  lookahead: 0.3,
  /** Expected gain (in damage) a move must clear. */
  moveThreshold: 1.5,
  /**
   * How much of a loaded missile's full shot counts when it's ready to fire
   * now (0: only its per-tick share over the reload, as when picking a range).
   */
  loadedShot: 1,
  /**
   * How much a step is discounted for the opponent stepping the same way
   * anyway: if they're closing, the range closes whether or not you move.
   */
  meetHalfway: 1,
  /** Random wobble on move decisions, so identical builds don't fight identically. */
  moveNoise: 0.5,
  /** How much damage taken counts against damage dealt, by tempo. */
  risk: { patient: 1.2, balanced: 1.0, relentless: 0.8 },
  /**
   * Risk is multiplied by this while you've less blood left than the
   * opponent. Behind in a race that ends in a decision on blood, guarding
   * only loses later: without it, a fighter with a shield facing a stronger
   * one guarded tick after tick and struck once or twice in a whole fight.
   * Win rates don't move (duel, 4,800 fights at rounds 3-9); fighters that
   * guard 4+ times and attack 2 or fewer went from 29 to 2-4.
   */
  behindRisk: 0.5,
  /** Stamina each tempo tries to keep in hand. */
  reserve: { patient: 45, balanced: 30, relentless: 15 },
  /** Cost (in damage) of each stamina point below the reserve. */
  staminaValue: 0.25,
  /** Extra cost of ending the tick exhausted. */
  exhaustCost: 4,
  /** Share of a guard's riposte bonus that's expected to get used next tick. */
  riposteFollow: 1,
  /** Starting belief about any opponent: attacks this often when able, worth this many ticks of evidence. */
  habitPrior: [0.8, 3],
  /** Random wobble on action values. */
  actionNoise: 0.6,
};

const tuningOf = (c) => c.tuning ?? AI_TUNING;

function rangeBias(pref, band, myExp) {
  if (myExp <= 0.3) return 0; // no point preferring a range where you can't hurt them
  const last = BANDS.length - 1;
  if (pref === 'hold') return (RANGE_BIAS * (last - band)) / last;
  if (pref === 'press') return (RANGE_BIAS * band) / last;
  return 0;
}

/**
 * How good each range is per tick: my expected damage there, minus theirs
 * weighted by caution, plus my range preference.
 */
function bandScores(mine, theirs, tactics, T) {
  const caution = T.caution[tactics.tempo] ?? T.caution.balanced;
  return mine.map(
    (m, b) => m - theirs[b] * caution + rangeBias(tactics.range, b, m) - (m <= 0.3 ? NO_OFFENSE_PENALTY : 0),
  );
}

/**
 * Best gain from moving in direction `dir`: the better range's advantage over
 * the horizon, minus the attacks given up while walking there. `floor`: the
 * farthest range anyone can stand at (combat.js minBand: in the holmgang no
 * one gives ground).
 */
function moveGain(score, band, dir, attackNow, T, floor = 0) {
  let gain = -Infinity;
  for (let b = band + dir; b >= floor && b < score.length; b += dir) {
    const steps = Math.abs(b - band);
    gain = Math.max(gain, (score[b] - score[band]) * T.horizon - steps * attackNow);
  }
  return gain;
}

/**
 * Each range's score, allowing that from there the opponent may take the
 * fight a band their way: a range looks safe only if they'd stay in it.
 */
function lookahead(score, oppScore, theirs, T, floor = 0) {
  if (!T.lookahead) return score;
  return score.map((s, b) => {
    const d = opponentDirection(oppScore, b, theirs[b], T, floor);
    return d ? s + T.lookahead * (score[b + d] - s) : s;
  });
}

/** Which way the opponent probably wants to move (−1, 0, +1), judged the same way. */
function opponentDirection(oppScore, band, oppAttackNow, T, floor = 0) {
  let dir = 0;
  let best = T.moveThreshold;
  for (const d of [-1, 1]) {
    const g = moveGain(oppScore, band, d, oppAttackNow, T, floor);
    if (g > best) {
      best = g;
      dir = d;
    }
  }
  return dir;
}

/**
 * Chance that stepping in `dir` actually changes the range this tick, over
 * standing still. An opponent stepping the same way changes it anyway
 * (AI_TUNING.meetHalfway; predictOpponent has them move 75% of the time).
 */
function moveSuccess(me, opp, band, dir, oppDir, T) {
  let p = F.stepChance(me);
  if (dir > 0 && oppDir < 0) p = F.pursuitChance(me, opp);
  else if (dir < 0 && oppDir > 0) p = 1 - F.pursuitChance(opp, me);
  else if (dir < 0 && band === GRAPPLE && oppDir === 0) p *= F.escapeChance(me, opp);
  else if (dir === oppDir) p -= T.meetHalfway * 0.75 * F.stepChance(opp) * p;
  return p;
}

/** Expected damage of attacking right now, or 0 if the best weapon here isn't ready or affordable. */
function attackValue(c, best, T = tuningOf(c)) {
  if (!best || best.exp < 0.3) return 0;
  if (F.isRanged(best.w) && !c.loaded[best.w.id]) return 0;
  if (c.stamina < F.attackCost(c, best.w)) return 0;
  return best.exp * shotNow(best.w, T);
}

/**
 * A loaded missile's shot is worth this many times its per-tick share
 * (expectedDamage spreads it over the reload): fired now, it's a whole shot.
 */
const shotNow = (w, T) => (F.isRanged(w) ? 1 + (w.reload ?? 0) * T.loadedShot : 1);

/**
 * Likely opponent actions this tick, as {type: probability}. Uses where they
 * want to go, whether they can attack, and how often they have when able.
 */
function predictOpponent(opp, me, band, oppDir, T) {
  if (opp.stunNext) return { stagger: 1 };
  const p = {};
  const moving = oppDir !== 0 ? 0.75 : 0;
  if (moving) p[oppDir > 0 ? 'advance' : 'retreat'] = moving;
  const stay = 1 - moving;
  const best = F.bestWeapon(opp, me, band);
  if (best && F.isRanged(best.w) && !opp.loaded[best.w.id]) {
    p.reload = stay;
    return p;
  }
  const [rate, weight] = T.habitPrior;
  const habit = (opp.habits.attacks + rate * weight) / (opp.habits.chances + weight);
  const attack = attackValue(opp, best) > 0 ? stay * habit : 0;
  if (attack) p.attack = attack;
  const rest = stay - attack;
  if (rest > 0) p[opp.stamina < 40 ? 'recover' : 'guard'] = rest;
  return p;
}

/**
 * Weapon to hold when not attacking: a one-handed one if that frees a carried
 * shield, otherwise the best weapon here.
 */
function guardReady(c, opp, band, here) {
  if (!F.shieldUsable(c, null) || (here && here.w.hands === 1)) return here?.w ?? c.ready;
  let best = null;
  for (const w of c.f.weapons) {
    if (w.hands !== 1 || F.isRanged(w)) continue;
    const exp = F.expectedDamage(c, opp, w, band);
    if (!best || exp > best.exp) best = { w, exp };
  }
  return best?.w ?? here?.w ?? c.ready;
}

/**
 * Every option this tick with its value in damage: attacking with each usable
 * weapon, reloading, guarding and recovering. Values count damage dealt
 * (given the opponent's likely action), damage taken (weighted by risk, and
 * with or without the shield depending on the weapon in hand), the riposte a
 * guard sets up, and stamina below the tempo's reserve.
 */
function options(me, opp, band, here, pOpp, T) {
  const tempo = me.tactics.tempo;
  const risk = (T.risk[tempo] ?? 1) * (me.blood < opp.blood ? (T.behindRisk ?? 1) : 1);
  const reserve = T.reserve[tempo] ?? 30;
  const ripostingNow = me.prevAction === 'guard';
  const restReady = guardReady(me, opp, band, here);

  const oppBest = F.bestWeapon(opp, me, band);
  const oppRest = guardReady(opp, me, band, oppBest);
  const oppReady = (type) => (type === 'attack' || type === 'reload' ? oppBest?.w : oppRest);
  const incoming = (myAction, myReady) =>
    oppBest && pOpp.attack
      ? pOpp.attack *
        F.expectedDamage(opp, me, oppBest.w, band, {
          defAction: myAction,
          defReady: myReady,
          riposte: opp.prevAction === 'guard',
        })
      : 0;
  const staminaCost = (spent, regen) => {
    const after = Math.min(me.f.staminaMax, me.stamina - spent + F.REGEN.base + regen);
    return T.staminaValue * Math.max(0, reserve - after) + (after < F.EXHAUSTED_BELOW ? T.exhaustCost : 0);
  };

  const out = [];
  for (const w of me.f.weapons) {
    const neutral = F.expectedDamage(me, opp, w, band);
    if (neutral < 0.3) continue;
    if (F.isRanged(w) && !me.loaded[w.id]) {
      // Reloading is worth the shot it sets up, a tick later.
      const value = T.riposteFollow * neutral - risk * incoming('reload', w) - staminaCost(F.RELOAD_COST * me.f.weightMult, 0);
      out.push({ act: { type: 'reload', weapon: w }, value });
      continue;
    }
    const cost = F.attackCost(me, w);
    if (me.stamina < cost) continue;
    let dealt = 0;
    for (const [type, pr] of Object.entries(pOpp)) {
      dealt +=
        pr * F.expectedDamage(me, opp, w, band, { defAction: type, defReady: oppReady(type), riposte: ripostingNow });
    }
    dealt *= shotNow(w, T);
    out.push({ act: { type: 'attack', weapon: w }, value: dealt - risk * incoming('attack', w) - staminaCost(cost, 0) });
  }

  // Guarding sets up a riposte next tick (already set up if the last action was a guard too).
  const w = here && here.exp >= 0.3 ? here.w : null;
  const riposteGain =
    w && !ripostingNow
      ? T.riposteFollow * (F.expectedDamage(me, opp, w, band, { riposte: true }) - here.exp)
      : 0;
  out.push({
    act: { type: 'guard', ready: restReady },
    value: riposteGain - risk * incoming('guard', restReady) - staminaCost(0, F.REGEN.guard),
  });
  out.push({
    act: { type: 'recover', ready: restReady },
    value: -risk * incoming('recover', restReady) - staminaCost(0, F.REGEN.recover),
  });
  return out;
}

/**
 * Pure with respect to fight state: reads `me` and `opp`, mutates nothing, so
 * both sides can decide on the same snapshot. The returned `ready` is the
 * weapon in hand this tick (it decides whether a shield can be used), and
 * `couldAttack` feeds the opponent's read of this fighter's habits.
 * @returns {{type: string, weapon?: object, ready: object|null, couldAttack: boolean}}
 */
export function decide(me, opp, band, rng) {
  // Horses (data/mounts.js): a polearm set against a charge to come.
  if (opp.mount) {
    const brace = braceFor(me, opp, band);
    if (brace) return brace;
  }
  const T = tuningOf(me);
  const mine = [];
  const theirs = [];
  for (let b = 0; b < BANDS.length; b++) {
    mine[b] = F.bestWeapon(me, opp, b)?.exp ?? 0;
    theirs[b] = F.bestWeapon(opp, me, b)?.exp ?? 0;
  }
  const here = F.bestWeapon(me, opp, band);
  const attackNow = attackValue(me, here, T);
  const oppScore = bandScores(theirs, mine, opp.tactics, T);
  // No giving ground (combat.js minBand, the holmgang): the same for both.
  const floor = me.minBand ?? 0;
  const oppDir = opponentDirection(oppScore, band, attackValue(opp, F.bestWeapon(opp, me, band), T), T, floor);

  const act = choose(me, opp, band, rng, T, { mine, theirs, here, attackNow, oppDir, oppScore, floor });
  act.ready = act.weapon ?? act.ready ?? here?.w ?? me.ready;
  // Would I rather fight one band closer? If their long weapon misses, I slip inside (combat.js).
  if (band + 1 < BANDS.length) {
    const score = bandScores(mine, theirs, me.tactics, T);
    act.closer = score[band + 1] > score[band];
  }
  act.couldAttack = attackNow > 0;
  return act;
}

function choose(me, opp, band, rng, T, { mine, theirs, here, attackNow, oppDir, oppScore, floor }) {
  // 1. Movement, shield up if there is one.
  if (me.stamina >= F.moveCost(me) + 5) {
    const score = lookahead(bandScores(mine, theirs, me.tactics, T), oppScore, theirs, T, floor);
    let dir = 0;
    let best = T.moveThreshold;
    for (const d of [-1, 1]) {
      if (band + d < floor || band + d >= BANDS.length) continue;
      const g =
        moveGain(score, band, d, attackNow, T, floor) * moveSuccess(me, opp, band, d, oppDir, T) + rng.range(-1, 1) * T.moveNoise;
      if (g > best) {
        best = g;
        dir = d;
      }
    }
    if (dir) return { type: dir > 0 ? 'advance' : 'retreat', ready: guardReady(me, opp, band, here) };
  }

  // 2. Act here: the option worth most, with a little noise.
  let pick = null;
  let bestValue = -Infinity;
  for (const { act, value } of options(me, opp, band, here, predictOpponent(opp, me, band, oppDir, T), T)) {
    const noisy = value + rng.range(-1, 1) * T.actionNoise;
    if (noisy > bestValue) {
      bestValue = noisy;
      pick = act;
    }
  }
  return pick;
}

/**
 * A rider's choice (data/mounts.js): shoot while the horse will stand, then
 * charge with the weapon whose charge is worth most, or get down if none is
 * worth what it gives up: the blow (less the chance a polearm braced
 * against it throws them) against the range it leaves them at, as `decide`
 * scores ranges, for the horizon's ticks.
 */
export function decideMounted(me, opp, band, rng) {
  const T = tuningOf(me);
  const mine = [];
  const theirs = [];
  for (let b = 0; b < BANDS.length; b++) {
    mine[b] = F.bestWeapon(me, opp, b)?.exp ?? 0;
    theirs[b] = F.bestWeapon(opp, me, b)?.exp ?? 0;
  }
  const score = bandScores(mine, theirs, me.tactics, T);
  const best = Math.max(...score.slice(band));
  // A foe with a polearm braces it, on guard (braceFor).
  const pole = opp.f.weapons.find((w) => w.slot === 'long' && !F.isRanged(w));
  const pBrace = pole ? Math.max(0, CHARGE.brace.guard + (me.mount.brace ?? 0)) : 0;
  let charge = null;
  for (const w of me.f.weapons) {
    if (!F.canCharge(w, band)) continue;
    const tb = F.chargeBand(w);
    const blow = F.expectedDamage(me, opp, w, tb, pole ? { defAction: 'guard', defReady: pole } : {}) * F.chargeBonus(me, w).power;
    const gain = (1 - pBrace) * blow - pBrace * CHARGE.fall - T.horizon * Math.max(0, best - score[tb]);
    if (!charge || gain > charge.gain) charge = { w, gain };
  }
  const mustCharge = me.mountedTicks + 1 >= (me.mount.ticks ?? CHARGE.ticks);
  // What they'd do on foot: still in the saddle while the horse will stand,
  // shooting or keeping their range; else from this tick (getting down
  // costs nothing).
  const foot = decide({ ...me, mount: null }, opp, band, rng);
  if (!mustCharge) return foot;
  if (charge && charge.gain > 0) return { type: 'charge', weapon: charge.w, ready: charge.w };
  return { ...foot, dismount: true };
}

/**
 * On foot against a rider whose charge comes this tick (it comes when their
 * horse says, data/mounts.js): brace a polearm for it.
 */
function braceFor(me, opp, band) {
  if (me.mount || opp.mountedTicks + 1 < (opp.mount.ticks ?? CHARGE.ticks)) return null;
  if (!opp.f.weapons.some((w) => F.canCharge(w, band))) return null;
  const pole = me.f.weapons.find((w) => w.slot === 'long' && !F.isRanged(w));
  return pole ? { type: 'guard', ready: pole } : null;
}
