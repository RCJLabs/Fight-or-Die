/**
 * Deterministic fight resolver: simulateFight(buildA, buildB, seed) → result.
 *
 * No DOM, no clock, no Math.random. All randomness comes from the seeded rng,
 * so (builds, seed) fully determines the fight. Each tick:
 *   1. Both fighters choose an action at the same time (ai.js).
 *   2. Attacks resolve at the current range, faster weapon first.
 *   3. Movement resolves. Opposite moves become a footwork contest.
 *   4. Bleeding, stamina regeneration, exhaustion.
 */
import { CLOSE, GRAPPLE } from '../data/constants.js';
import { decide } from './ai.js';
import { deriveFighter } from './fighter.js';
import * as F from './formulas.js';
import { createRng } from './rng.js';

export const DEFAULT_MAX_TICKS = 60;
/** At time-out, closer than this on condition = draw. */
const DECISION_MARGIN = 6;

export function createCombatant(fighter, side) {
  const ranged = fighter.weapons.filter(F.isRanged);
  return {
    side,
    f: fighter,
    blood: 100,
    stamina: fighter.staminaMax,
    wounds: { head: 0, torso: 0, arms: 0, legs: 0 }, // level 0–3, derived from `hurt`
    hurt: { head: 0, torso: 0, arms: 0, legs: 0 }, // cumulative damage per location
    ammo: Object.fromEntries(ranged.map((w) => [w.id, w.ammo ?? 0])),
    loaded: Object.fromEntries(ranged.map((w) => [w.id, true])),
    reloadLeft: Object.fromEntries(ranged.map((w) => [w.id, 0])),
    edge: Object.fromEntries(fighter.weapons.filter((w) => w.brittle).map((w) => [w.id, 1])),
    ready: null,
    action: null,
    prevAction: null,
    shieldFouled: false,
    firstStrikeUsed: false,
    stunNext: false,
    dead: false,
    deathCause: null,
    wasExhausted: false,
    stats: { attacks: 0, hits: 0, damage: 0, turned: 0, gaps: 0, blocks: 0, misfires: 0, byWeapon: {} },
  };
}

function defaultNames(fa, fb) {
  if (fa.name !== fb.name) return { a: fa.name, b: fb.name };
  return { a: `${fa.name} A`, b: `${fb.name} B` };
}

const condition = (c) => c.blood - 8 * (c.wounds.head + c.wounds.torso + c.wounds.arms + c.wounds.legs);

const firstStrikeReady = (c, w, band) =>
  c.f.mods.firstStrike > 0 && !c.firstStrikeUsed && band === CLOSE && w.slot === 'main';

/**
 * @param {object} buildA
 * @param {object} buildB
 * @param {string|number} seed
 * @param {{maxTicks?: number, startBand?: number, names?: {a: string, b: string}}} [opts]
 */
export function simulateFight(buildA, buildB, seed, opts = {}) {
  const rng = createRng(seed);
  const maxTicks = opts.maxTicks ?? DEFAULT_MAX_TICKS;
  const fa = deriveFighter(buildA);
  const fb = deriveFighter(buildB);
  const a = createCombatant(fa, 'a');
  const b = createCombatant(fb, 'b');
  const names = opts.names ?? defaultNames(fa, fb);
  const events = [];
  const ticksAt = [0, 0, 0, 0];
  let band = opts.startBand ?? 0;
  let t = 0;

  while (t < maxTicks) {
    t++;

    // 1. Choose actions simultaneously: both decide on the same state, then commit.
    const choices = [
      [a, b],
      [b, a],
    ].map(([me, opp]) => (me.stunNext ? { type: 'stagger', ready: me.ready } : decide(me, opp, band, rng)));
    for (const [i, me] of [a, b].entries()) {
      me.action = choices[i];
      me.ready = choices[i].ready;
      if (me.action.type === 'stagger') {
        me.stunNext = false;
        events.push({ t, type: 'stagger', who: me.side });
      }
      payCost(me);
    }

    // 2. Attacks at the current range. Initiative: weapon speed, fit for this range, luck.
    const attackers = [a, b]
      .filter((c) => c.action.type === 'attack')
      .map((c) => {
        const w = c.action.weapon;
        const init = w.speed + 3 * F.weaponEff(w, band) + rng.range(0, 4) + (firstStrikeReady(c, w, band) ? 4 : 0);
        return { c, init };
      })
      .sort((x, y) => y.init - x.init);
    for (const { c } of attackers) {
      if (c.dead) continue;
      const opp = c === a ? b : a;
      resolveAttack(c, opp, c.action.weapon, band, rng, t, events);
    }
    for (const c of [a, b]) {
      if (!c.dead && c.action.type === 'reload') doReload(c, t, events);
    }
    if (a.dead || b.dead) {
      events.push(snapshotTick(t, band, a, b));
      break;
    }

    // 3. Movement.
    band = resolveMovement(a, b, band, rng, t, events);
    ticksAt[band]++;

    // 4. Bleeding, regen.
    endOfTick(a, t, events);
    endOfTick(b, t, events);
    events.push(snapshotTick(t, band, a, b));
    a.prevAction = a.action.type;
    b.prevAction = b.action.type;
    if (a.dead || b.dead) break;
  }

  let winner = null;
  let method;
  if (a.dead && b.dead) {
    method = 'mutual';
  } else if (a.dead || b.dead) {
    winner = a.dead ? 'b' : 'a';
    method = (a.dead ? a : b).deathCause;
  } else {
    const diff = condition(a) - condition(b);
    if (Math.abs(diff) < DECISION_MARGIN) method = 'draw';
    else {
      winner = diff > 0 ? 'a' : 'b';
      method = 'decision';
    }
  }
  events.push({ t, type: 'end', winner, method });

  const snapshot = (c) => ({
    blood: Math.max(0, Math.round(c.blood)),
    stamina: Math.round(c.stamina),
    wounds: { ...c.wounds },
    stats: c.stats,
  });

  return {
    seed: String(seed),
    winner,
    method,
    ticks: t,
    names,
    builds: { a: buildA, b: buildB },
    staminaMax: { a: fa.staminaMax, b: fb.staminaMax },
    synergies: { a: fa.synergies, b: fb.synergies },
    final: { a: snapshot(a), b: snapshot(b) },
    ticksAt,
    events,
  };
}

function snapshotTick(t, band, a, b) {
  const s = (c) => ({ blood: Math.max(0, Math.round(c.blood)), stamina: Math.round(c.stamina), dead: c.dead });
  return { t, type: 'tick', band, a: s(a), b: s(b) };
}

function payCost(c) {
  const act = c.action;
  let cost = 0;
  if (act.type === 'attack') cost = F.attackCost(c, act.weapon);
  else if (act.type === 'advance' || act.type === 'retreat') cost = F.moveCost(c);
  else if (act.type === 'reload') cost = F.RELOAD_COST * c.f.weightMult;
  c.stamina = Math.max(0, c.stamina - cost);
}

function resolveAttack(att, def, w, band, rng, t, events) {
  const s = att.stats;
  const ws = (s.byWeapon[w.id] ??= { attacks: 0, hits: 0, damage: 0, kills: 0 });
  s.attacks++;
  ws.attacks++;
  att.ready = w;

  const ev = { t, type: 'attack', who: att.side, weapon: w.id, band };
  events.push(ev);

  if (F.isRanged(w)) {
    att.ammo[w.id]--;
    if (w.reload) {
      att.loaded[w.id] = false;
      att.reloadLeft[w.id] = w.reload;
    }
    if (att.ammo[w.id] <= 0) ev.lastShot = true;
    if (w.misfire && rng.chance(w.misfire)) {
      ev.outcome = 'misfire';
      s.misfires++;
      return;
    }
  }

  const firstStrike = firstStrikeReady(att, w, band);
  if (band === CLOSE && w.slot === 'main') att.firstStrikeUsed = true;
  const riposte = att.prevAction === 'guard';

  const loc = rng.weighted(F.locationEntries(att.f.tactics.target));
  ev.loc = loc;
  const acc = F.accuracy(att, w, band, loc) + (firstStrike ? 0.2 : 0) + (riposte ? F.RIPOSTE.accuracy : 0);
  const defense = F.passiveDefense(def) + F.actionDefense(def, w, band);
  const pHit = F.clamp(acc - defense, 0.05, 0.95);

  if (!rng.chance(pHit)) {
    // Attribute some misses to the shield (always in play against missiles).
    const blocked = F.shieldInPlay(def, band) && (def.action.type === 'guard' || F.isRanged(w)) && rng.chance(0.6);
    ev.outcome = blocked ? 'blocked' : 'miss';
    if (blocked) {
      def.stats.blocks++;
      if (w.foulsShield) {
        def.shieldFouled = true;
        ev.fouled = true;
      }
    }
    return;
  }

  const { attack } = F.bestAttack(att, def, w, loc);
  const armor = def.f.armor[loc] ?? null;
  let covered = !!armor && rng.chance(armor.coverage);
  let gap = false;
  if (covered && attack.type === 'thrust' && rng.chance(F.gapChance(att, w))) {
    covered = false;
    gap = true;
  }
  const red = covered ? F.reduction(w, attack.type, armor) : 0;
  const mult = F.powerMult(att) * F.edgeOf(att, w) * (firstStrike ? 1.3 : 1) * (riposte ? F.RIPOSTE.power : 1);
  const dmg = Math.round(attack.power * F.weaponEff(w, band) * mult * rng.range(0.8, 1.2) * (1 - red));

  s.hits++;
  ws.hits++;
  s.damage += dmg;
  ws.damage += dmg;
  if (gap) s.gaps++;
  if (covered && dmg < 6) s.turned++;

  // Brittle edges (obsidian) chip when they hit metal.
  if (covered && w.brittle && armor.material.metal) {
    att.edge[w.id] = Math.max(F.MIN_EDGE, att.edge[w.id] - w.brittle);
    ev.chipped = true;
  }

  Object.assign(ev, {
    attackType: attack.type,
    armor: armor?.item.id ?? null,
    firstStrike,
    riposte,
    dmg,
    outcome: covered ? (dmg < 6 ? 'deflected' : 'through') : gap ? 'gap' : 'hit',
  });

  const res = applyDamage(def, loc, dmg, rng);
  Object.assign(ev, res);
  if (def.dead) {
    def.deathCause = 'killed';
    ws.kills++;
    events.push({ t, type: 'death', who: def.side, cause: 'killed', by: w.id });
  }
}

function applyDamage(def, loc, dmg, rng) {
  const sev = F.severity(dmg);
  def.blood -= dmg;
  def.hurt[loc] += dmg;
  const before = def.wounds[loc];
  def.wounds[loc] = F.woundLevel(loc, def.hurt[loc]);
  let stunned = false;
  if (loc === 'head' && dmg >= 12 && rng.chance(0.6)) {
    def.stunNext = true;
    stunned = true;
  }
  const lethal = (loc === 'head' || loc === 'torso') && def.wounds[loc] >= 3;
  if (lethal || def.blood <= 0) def.dead = true;
  return { sev, woundLevel: def.wounds[loc], woundUp: def.wounds[loc] > before, stunned, lethal };
}

function doReload(c, t, events) {
  const w = c.action.weapon;
  c.reloadLeft[w.id] = Math.max(0, c.reloadLeft[w.id] - 1);
  if (c.reloadLeft[w.id] === 0) c.loaded[w.id] = true;
  events.push({ t, type: 'reload', who: c.side, weapon: w.id, done: c.loaded[w.id] });
}

const dirOf = (act) => (act.type === 'advance' ? 1 : act.type === 'retreat' ? -1 : 0);
const clampBand = (x) => Math.max(0, Math.min(GRAPPLE, x));

function resolveMovement(a, b, band, rng, t, events) {
  const da = dirOf(a.action);
  const db = dirOf(b.action);
  if (da === 0 && db === 0) return band;

  // Same direction: both close in, or both back off.
  if (da === db) {
    const to = clampBand(band + da);
    if (to !== band) events.push({ t, type: 'move', kind: da > 0 ? 'both-close' : 'both-back', from: band, to });
    return to;
  }

  // Opposite directions: footwork contest. The pursuer has a slight edge.
  if (da !== 0 && db !== 0) {
    const adv = da > 0 ? a : b;
    const ret = da > 0 ? b : a;
    const pAdv = F.clamp(0.55 + (F.mobility(adv) - F.mobility(ret)), 0.15, 0.9);
    const advWins = rng.chance(pAdv);
    const to = clampBand(band + (advWins ? 1 : -1));
    events.push({ t, type: 'move', kind: 'contest', who: adv.side, winner: advWins ? adv.side : ret.side, from: band, to });
    return to;
  }

  // One moves, the other stands.
  const mover = da !== 0 ? a : b;
  const other = mover === a ? b : a;
  const dir = da || db;
  const to = clampBand(band + dir);
  if (to === band) return band;

  let kind = dir > 0 ? 'advance' : 'retreat';
  let p = mover.wounds.legs >= 3 ? 0.35 : 1;
  if (band === GRAPPLE && dir < 0 && other.action.type !== 'recover' && other.action.type !== 'stagger') {
    // Breaking a clinch against someone who's holding on.
    kind = 'escape';
    p *= F.clamp(
      0.45 + (F.mobility(mover) - F.mobility(other)) * 0.5 + mover.f.mods.grapple - other.f.mods.grapple,
      0.15,
      0.85,
    );
  }
  const ok = rng.chance(p);
  events.push({ t, type: 'move', kind, who: mover.side, ok, from: band, to: ok ? to : band });
  return ok ? to : band;
}

function endOfTick(c, t, events) {
  if (c.dead) return;
  const sev = c.wounds.head + c.wounds.torso + c.wounds.arms + c.wounds.legs;
  if (sev > 0) {
    c.blood -= sev * F.BLEED_PER_SEVERITY;
    if (c.blood <= 0) {
      c.blood = 0;
      c.dead = true;
      c.deathCause = 'bled out';
      events.push({ t, type: 'death', who: c.side, cause: 'bled out' });
      return;
    }
  }
  const act = c.action.type;
  const regen = F.REGEN.base + (act === 'guard' ? F.REGEN.guard : act === 'recover' ? F.REGEN.recover : 0);
  c.stamina = Math.min(c.f.staminaMax, c.stamina + regen);

  const ex = F.isExhausted(c);
  if (ex && !c.wasExhausted) events.push({ t, type: 'exhausted', who: c.side });
  c.wasExhausted = ex;
}
