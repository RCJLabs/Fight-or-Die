/**
 * Fighter AI. Both sides use it. The player influences it only through
 * tactics (range preference, target, tempo).
 *
 * Each tick:
 *  1. Score every range band: my expected damage there minus theirs, plus tactic bias.
 *  2. If a better band is worth the stamina, move toward it.
 *  3. Otherwise attack, reload, guard or recover here, depending on tempo and stamina.
 */
import { BANDS } from '../data/constants.js';
import * as F from './formulas.js';

/** How much the opponent's threat at a band counts against it. */
const CAUTION = { patient: 1.0, balanced: 0.85, relentless: 0.6 };
const RANGE_BIAS = 1.5;
/**
 * Penalty for standing where you can't hurt them at all. Without it, two
 * cautious fighters with no ranged weapons would stare at each other until time runs out.
 */
const NO_OFFENSE_PENALTY = 2.5;
/** Don't move unless the target band beats the current one by this much. */
const MOVE_THRESHOLD = 0.75;
/** Small chance to flip attack/hold, so identical builds don't fight identically. */
const IMPULSE = 0.08;

function rangeBias(pref, band, myExp) {
  if (myExp <= 0.3) return 0; // no point preferring a band where you can't hurt them
  const last = BANDS.length - 1;
  if (pref === 'hold') return (RANGE_BIAS * (last - band)) / last;
  if (pref === 'press') return (RANGE_BIAS * band) / last;
  return 0;
}

function restOrGuard(threatHere) {
  return threatHere < 1.5 ? { type: 'recover' } : { type: 'guard' };
}

/**
 * Pure with respect to fight state: reads `me` and `opp`, mutates nothing, so
 * both sides can decide on the same snapshot. The returned `ready` is the
 * weapon in hand this tick (it decides whether a shield can be used).
 * @returns {{type: string, weapon?: object, ready: object|null}}
 */
export function decide(me, opp, band, rng) {
  const act = choose(me, opp, band, rng);
  act.ready = act.weapon ?? F.bestWeapon(me, opp, band)?.w ?? me.ready;
  return act;
}

function choose(me, opp, band, rng) {
  const tac = me.f.tactics;
  const caution = CAUTION[tac.tempo] ?? CAUTION.balanced;

  const mine = [];
  const theirs = [];
  const scores = [];
  for (let b = 0; b < BANDS.length; b++) {
    mine[b] = F.bestWeapon(me, opp, b)?.exp ?? 0;
    theirs[b] = F.bestWeapon(opp, me, b)?.exp ?? 0;
    scores[b] =
      mine[b] -
      theirs[b] * caution +
      rangeBias(tac.range, b, mine[b]) -
      (mine[b] <= 0.3 ? NO_OFFENSE_PENALTY : 0) +
      rng.range(-0.4, 0.4);
  }

  let target = band;
  for (let b = 0; b < scores.length; b++) if (scores[b] > scores[target]) target = b;
  if (scores[band] >= scores[target] - MOVE_THRESHOLD) target = band;

  const here = F.bestWeapon(me, opp, band);

  if (target !== band && me.stamina >= F.moveCost(me) + 5) {
    return { type: target > band ? 'advance' : 'retreat' };
  }

  if (!here || here.exp < 0.3) return restOrGuard(theirs[band]);

  const w = here.w;
  if (F.isRanged(w) && !me.loaded[w.id]) return { type: 'reload', weapon: w };

  const cost = F.attackCost(me, w);
  if (me.stamina < cost) return restOrGuard(theirs[band]);

  const after = me.stamina - cost;
  const oppTired = F.isExhausted(opp);
  const oppHurt = opp.blood < 40;
  let attack;
  switch (tac.tempo) {
    case 'relentless':
      attack = true;
      break;
    case 'patient':
      attack = after >= 30 || oppTired || oppHurt;
      break;
    default:
      attack = after >= 20 || oppTired;
  }
  if (rng.chance(IMPULSE)) attack = !attack;

  return attack ? { type: 'attack', weapon: w } : restOrGuard(theirs[band]);
}
