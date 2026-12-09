/**
 * Deterministic fight resolver: simulateFight(buildA, buildB, seed) → result.
 *
 * No DOM, no clock, no Math.random. All randomness comes from the seeded rng,
 * so (builds, seed) fully determines the fight. Each tick:
 *   1. Both fighters choose an action at the same time (ai.js).
 *   2. Attacks resolve at the current range, faster weapon first.
 *   3. Movement resolves. Opposite moves become a footwork contest.
 *   4. Bleeding, stamina regeneration, exhaustion.
 *
 * A duel custom (data/customs.js, opts.custom) can end a fight with a
 * fighter out of it alive: they yield, or take first blood. They're out as
 * the dead are (`dead`), with that cause. The holmgang's lets no one give
 * ground and wears shields out. The munus's has a crowd whose favor goes to
 * bold, bloody fighting; the beaten appeal to it, and it spares the ones it
 * favors.
 */
import { ARENAS } from '../data/arenas.js';
import { CLOSE, GRAPPLE, REACH } from '../data/constants.js';
import { CUSTOMS } from '../data/customs.js';
import { ITEMS } from '../data/items/index.js';
import { CHARGE, MOUNTS } from '../data/mounts.js';
import { ORDERS } from '../data/orders.js';
import { BATTLE_CRIES, TACTIC_SWITCHES } from '../data/tactics.js';
import { decide, decideMounted } from './ai.js';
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
    /** The tactics in force: the build's, until its switch (if any) fires. */
    tactics: { range: fighter.tactics.range, target: fighter.tactics.target, tempo: fighter.tactics.tempo },
    switched: false,
    /** A battle cry in force (BATTLE_CRIES): { kind, left, before }, or null. */
    cry: null,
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
    /** This tick: a blow landed on this fighter (stops a rush into the clinch). */
    struck: false,
    /** This tick: the opponent's long weapon missed this fighter (its id), a chance to slip inside. */
    slipPast: null,
    stunNext: false,
    /** Share of each piece of armor's stopping power that `sunder` blows have split. */
    wear: { head: 0, torso: 0, arms: 0, legs: 0 },
    /** Missiles `proof` armor will still stop, by location. */
    proofLeft: Object.fromEntries(Object.entries(fighter.armor).filter(([, a]) => a.item.proof).map(([loc]) => [loc, 1])),
    /** Extra bleeding a turn from `bleed` wounds. */
    bleedRate: 0,
    /** What the opponent's AI has seen: how often this fighter attacked when it could. */
    habits: { chances: 0, attacks: 0 },
    dead: false,
    deathCause: null,
    wasExhausted: false,
    stats: { attacks: 0, hits: 0, damage: 0, turned: 0, gaps: 0, blocks: 0, misfires: 0, byWeapon: {} },
  };
}

/** Has a switch's condition (TACTIC_SWITCHES) come about? */
function switchHolds(cond, me, opp) {
  switch (cond.id) {
    case 'hurt':
      return me.blood < cond.blood;
    case 'ahead':
      return me.blood - opp.blood >= cond.margin;
    case 'their-ammo':
      return F.shotsLeft(opp) === 0;
    case 'tired':
      return F.isExhausted(me);
  }
  return false;
}

/** Fires the build's tactics switch, once, when its condition first holds. */
function trySwitch(me, opp, t, events) {
  const sw = me.f.tactics.switch;
  if (!sw || me.switched) return;
  const cond = TACTIC_SWITCHES.find((c) => c.id === sw.when);
  if (!cond || !switchHolds(cond, me, opp)) return;
  me.switched = true;
  me.tactics = { ...me.tactics, ...sw.then };
  // During a battle cry the cry's tactics hold; the switch's come after.
  if (me.cry) {
    for (const k of ['range', 'tempo']) if (sw.then[k]) me.cry.before[k] = sw.then[k];
    me.tactics = { ...me.tactics, ...BATTLE_CRIES[me.cry.kind].tactics };
  }
  events.push({ t, type: 'switch', who: me.side, when: sw.when, tactics: { ...me.tactics } });
}

/** A build's battle cry ({ t, kind }), if it's a real one. */
function cryOf(build) {
  const c = build?.cry;
  return c && Number.isInteger(c.t) && c.t >= 1 && Object.hasOwn(BATTLE_CRIES, c.kind) ? { t: c.t, kind: c.kind } : null;
}

/** A battle cry called on this tick: its tactics, and stamina back. */
function startCry(fight, c, t, events) {
  const cry = fight.cries[c.side];
  if (!cry || cry.t !== t || c.dead) return;
  const k = BATTLE_CRIES[cry.kind];
  c.cry = { kind: cry.kind, left: k.ticks, before: { range: c.tactics.range, tempo: c.tactics.tempo } };
  c.tactics = { ...c.tactics, ...k.tactics };
  c.stamina = Math.min(c.f.staminaMax, c.stamina + k.stamina);
  events.push({ t, type: 'cry', who: c.side, kind: cry.kind });
}

/** A tick of the cry gone; at its end, the tactics from before it. */
function endCry(c) {
  if (!c.cry || --c.cry.left > 0) return;
  c.tactics = { ...c.tactics, ...c.cry.before };
  c.cry = null;
}

/**
 * Wounds a build carries into the fight (a lingering wound from the run,
 * a Last stand's fights), as levels by location: the damage taken there
 * starts at that level's threshold. Blood starts full unless the build
 * says otherwise (`blood`, 1-100: a Last stand), and like any wound it
 * bleeds once the fighting starts.
 */
function carryWounds(c, wounds, blood = null) {
  if (blood != null) c.blood = Math.max(1, Math.min(100, Math.round(blood)));
  if (!wounds) return;
  for (const loc of Object.keys(c.wounds)) {
    const level = Math.min(3, wounds[loc] ?? 0);
    if (level > 0) {
      c.hurt[loc] = F.WOUND_THRESHOLDS[loc][level - 1];
      c.wounds[loc] = level;
    }
  }
}

function defaultNames(fa, fb) {
  if (fa.name !== fb.name) return { a: fa.name, b: fb.name };
  return { a: `${fa.name} A`, b: `${fb.name} B` };
}

const condition = (c) => c.blood - 8 * (c.wounds.head + c.wounds.torso + c.wounds.arms + c.wounds.legs);

/** A first strike: from training (mods.firstStrike) or the weapon's own `firstBlow`. */
const firstStrikeReady = (c, w, band) =>
  (c.f.mods.firstStrike > 0 || !!w.firstBlow) && !c.firstStrikeUsed && band === CLOSE && w.slot === 'main';

/**
 * @param {object} buildA
 * @param {object} buildB
 * @param {string|number} seed
 * @param {{maxTicks?: number, startBand?: number, names?: {a: string, b: string}, arena?: string, custom?: string}} [opts]
 */
export function simulateFight(buildA, buildB, seed, opts = {}) {
  const fight = createFight(buildA, buildB, seed, opts);
  while (!fight.over) stepFight(fight);
  return fightResult(fight);
}

/** Fight state that can be advanced one tick at a time (and cloned for AI analysis). */
export function createFight(buildA, buildB, seed, opts = {}) {
  // Battle orders (data/orders.js): either side's field replaces a drawn
  // battlefield, and either side's band opens the fight (the closer, if both).
  const oa = buildA.order ? ORDERS[buildA.order] : null;
  const ob = buildB.order ? ORDERS[buildB.order] : null;
  const field = oa?.field ?? ob?.field;
  const arena = opts.arena && field ? field : opts.arena ?? null;
  const custom = opts.custom && Object.hasOwn(CUSTOMS, opts.custom) ? opts.custom : null;
  const rules = custom ? CUSTOMS[custom] : null;
  const bands = [oa?.band, ob?.band].filter((x) => x != null);
  const band = opts.startBand ?? (bands.length ? Math.max(...bands) : arena ? ARENAS[arena].startBand ?? 0 : 0);
  const fa = deriveFighter(buildA, arena, ob?.foe);
  const fb = deriveFighter(buildB, arena, oa?.foe);
  const a = createCombatant(fa, 'a');
  const b = createCombatant(fb, 'b');
  carryWounds(a, buildA.wounds, buildA.blood);
  carryWounds(b, buildB.wounds, buildB.blood);
  // Horses (data/mounts.js), learned as training (an item's `mount`): a
  // rider opens mounted, with room to charge and a weapon to charge with.
  // Not in a duel custom: those are fought on foot.
  for (const [c, build] of [
    [a, buildA],
    [b, buildB],
  ]) {
    const horseId = build.mount ?? (build.perks ?? []).map((p) => ITEMS[p]?.mount).find(Boolean);
    const horse = horseId && !custom ? MOUNTS[horseId] : null;
    if (horse && c.f.weapons.some((w) => F.canCharge(w, band))) {
      c.mount = horse;
      c.mountedTicks = 0;
    }
  }
  for (const c of [a, b]) {
    // No giving ground (the holmgang): the farthest range they can stand at,
    // the closest the fight has come to short of the clinch (the AI reads it
    // too).
    if (rules?.holdGround) c.minBand = Math.min(band, CLOSE);
    // Shields used up in turn (the holmgang): how many are left, and the
    // blows the one in use has stopped.
    if (rules?.shields && c.f.shield) {
      c.shields = rules.shields;
      c.shieldWear = 0;
    }
    // The crowd (the munus): its favor, and whether it's with them (at
    // missio or more) as last told.
    if (rules?.crowd) {
      c.favor = 0;
      c.crowdWith = false;
    }
  }
  const events = [];
  for (const [side, o] of [
    ['a', oa],
    ['b', ob],
  ])
    if (o) events.push({ t: 0, type: 'order', who: side, order: o.id });
  for (const c of [a, b]) if (c.mount) events.push({ t: 0, type: 'mounted', who: c.side, horse: c.mount.id });
  return {
    seed: String(seed),
    rng: createRng(seed),
    maxTicks: opts.maxTicks ?? DEFAULT_MAX_TICKS,
    builds: { a: buildA, b: buildB },
    // Battle cries to come. A clone (the AI looking ahead) knows none of
    // them, so nothing before a cry plays differently for it.
    cries: { a: cryOf(buildA), b: cryOf(buildB) },
    names: opts.names ?? defaultNames(fa, fb),
    a,
    b,
    arena,
    ...(custom ? { custom } : {}),
    band,
    t: 0,
    ticksAt: [0, 0, 0, 0],
    events,
    over: false,
  };
}

/**
 * Copy of a fight that continues with its own rng, for rollouts. Items and
 * derived fighters are immutable and shared; everything that changes is copied.
 * Events start empty.
 */
export function cloneFight(fight, seed) {
  const copy = ({ f, action, ready, decide: policy, tuning, ...rest }) => ({
    ...structuredClone(rest),
    f,
    action,
    ready,
    decide: policy,
    tuning,
  });
  return { ...fight, rng: createRng(seed), a: copy(fight.a), b: copy(fight.b), ticksAt: [...fight.ticksAt], events: [], cries: { a: null, b: null } };
}

/**
 * Advance one tick. `force` replaces the AI's choice for a side, e.g.
 * `{ a: { type: 'guard' } }` (used by the decision oracle in tools/).
 */
export function stepFight(fight, force = {}) {
  if (fight.over) return fight;
  const { rng, a, b, events } = fight;
  const custom = fight.custom ? CUSTOMS[fight.custom] : null;
  const t = ++fight.t;

  // 0. A battle cry called on this tick; tactics switches whose condition has come about.
  for (const c of [a, b]) startCry(fight, c, t, events);
  for (const [me, opp] of [
    [a, b],
    [b, a],
  ])
    trySwitch(me, opp, t, events);

  // 1. Choose actions simultaneously: both decide on the same state, then commit.
  const choices = [
    [a, b],
    [b, a],
  ].map(([me, opp]) => {
    if (me.stunNext) return { type: 'stagger', ready: me.ready };
    const forced = force[me.side];
    if (forced) return { ...forced, ready: forced.weapon ?? forced.ready ?? me.ready };
    if (me.mount) return decideMounted(me, opp, fight.band, rng);
    // `me.decide` / `me.tuning` let tools/ai-lab.js seat a different AI on one side.
    return (me.decide ?? decide)(me, opp, fight.band, rng);
  });
  for (const [i, me] of [a, b].entries()) {
    me.action = choices[i];
    me.ready = choices[i].ready;
    const type = me.action.type;
    if (me.action.couldAttack && type !== 'advance' && type !== 'retreat') {
      me.habits.chances++;
      if (type === 'attack') me.habits.attacks++;
    }
    if (me.action.type === 'stagger') {
      me.stunNext = false;
      events.push({ t, type: 'stagger', who: me.side });
    }
    payCost(me);
    // The crowd (the munus) jeers a step back and a turn behind the guard.
    if (me.favor != null) {
      if (type === 'retreat') cheer(me, -custom.crowd.back, custom);
      else if (type === 'guard') cheer(me, -custom.crowd.guard, custom);
    }
  }

  // 2. Attacks at the current range. Initiative: weapon speed, fit for this range, luck.
  const band = fight.band;
  for (const c of [a, b]) {
    c.struck = false;
    c.slipPast = null;
  }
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
    resolveAttack(c, opp, c.action.weapon, band, rng, t, events, custom);
  }
  for (const c of [a, b]) {
    if (!c.dead && c.action.type === 'reload') doReload(c, t, events);
  }
  if (a.dead || b.dead) {
    events.push(snapshotTick(t, band, a, b));
    fight.over = true;
    return fight;
  }

  // 3. Movement: a charge (data/mounts.js) covers the ground whatever the foe does.
  const chargers = [a, b].filter((c) => c.mount && c.action.type === 'charge');
  for (const c of [a, b]) {
    if (c.mount && c.action.dismount) {
      events.push({ t, type: 'dismount', who: c.side, horse: c.mount.id });
      c.mount = null;
    }
  }
  fight.band = chargers.length ? resolveCharges(fight, chargers, band, rng, t, events, custom) : resolveMovement(a, b, band, rng, t, events);
  for (const c of [a, b]) {
    if (!c.mount) continue;
    // Brought too close for a charge, a rider gets down without one.
    if (c.f.weapons.some((w) => F.canCharge(w, fight.band))) c.mountedTicks++;
    else {
      events.push({ t, type: 'dismount', who: c.side, horse: c.mount.id });
      c.mount = null;
    }
  }
  if (a.dead || b.dead) {
    events.push(snapshotTick(t, fight.band, a, b));
    fight.over = true;
    return fight;
  }
  fight.ticksAt[fight.band]++;
  // No giving ground (the holmgang): the range closed to is the farthest they can stand at now.
  if (a.minBand != null) for (const c of [a, b]) c.minBand = Math.max(c.minBand, Math.min(fight.band, CLOSE));

  // 4. Bleeding, regen.
  endOfTick(a, t, events, custom);
  endOfTick(b, t, events, custom);
  endCry(a);
  endCry(b);
  // The crowd (the munus): who it's with now.
  if (a.favor != null) for (const c of [a, b]) crowdTurns(c, t, events, custom);
  events.push(snapshotTick(t, fight.band, a, b));
  a.prevAction = a.action.type;
  b.prevAction = b.action.type;
  if (a.dead || b.dead || t >= fight.maxTicks) fight.over = true;
  return fight;
}

/** Outcome of a finished (or timed-out) fight: winner, method, and per-side condition. */
export function fightOutcome(fight) {
  const { a, b } = fight;
  if (a.dead && b.dead) return { winner: null, method: 'mutual' };
  if (a.dead || b.dead) return { winner: a.dead ? 'b' : 'a', method: (a.dead ? a : b).deathCause };
  const diff = condition(a) - condition(b);
  if (Math.abs(diff) < DECISION_MARGIN) return { winner: null, method: 'draw' };
  return { winner: diff > 0 ? 'a' : 'b', method: 'decision' };
}

/** Fields whose "a" or "b" names a side. */
const SIDE_FIELDS = new Set(['who', 'winner', 'side']);

/**
 * The same fight seen from the other side: a fight result with sides a and
 * b swapped throughout (keys, and the side named by who, winner and side).
 * A live opponent who fought as side b sees their fight this way, as if
 * they were a (bot.js fightOpponent).
 */
export function mirrorResult(value, key = null) {
  if (Array.isArray(value)) return value.map((v) => mirrorResult(v));
  if (value && typeof value === 'object') {
    const out = {};
    for (const [k, v] of Object.entries(value)) {
      const to = k === 'a' ? 'b' : k === 'b' ? 'a' : k;
      out[to] = mirrorResult(v, k);
    }
    return out;
  }
  if (SIDE_FIELDS.has(key) && (value === 'a' || value === 'b')) return value === 'a' ? 'b' : 'a';
  return value;
}

export function fightResult(fight) {
  const { a, b, t, events } = fight;
  const { winner, method } = fightOutcome(fight);
  events.push({ t, type: 'end', winner, method });

  const snapshot = (c) => ({
    blood: Math.max(0, Math.round(c.blood)),
    stamina: Math.round(c.stamina),
    wounds: { ...c.wounds },
    stats: c.stats,
  });

  return {
    seed: fight.seed,
    ...(fight.arena ? { arena: fight.arena } : {}),
    ...(fight.custom ? { custom: fight.custom } : {}),
    winner,
    method,
    ticks: t,
    names: fight.names,
    builds: fight.builds,
    staminaMax: { a: a.f.staminaMax, b: b.f.staminaMax },
    synergies: { a: a.f.synergies, b: b.f.synergies },
    final: { a: snapshot(a), b: snapshot(b) },
    ticksAt: fight.ticksAt,
    events,
  };
}

/** Ways out of a fight alive (data/customs.js): `dead`, but not dead. */
const OUT_ALIVE = new Set(['yielded', 'first blood', 'missio']);

function snapshotTick(t, band, a, b) {
  const s = (c) => {
    const out = c.dead && OUT_ALIVE.has(c.deathCause);
    return {
      blood: Math.max(0, Math.round(c.blood)),
      stamina: Math.round(c.stamina),
      dead: c.dead && !out,
      // Out of the fight alive: the cause.
      ...(out ? { out: c.deathCause } : {}),
      // Shields left, where they wear out (the holmgang).
      ...(c.shields != null ? { shields: c.shields } : {}),
      // The crowd's favor (the munus).
      ...(c.favor != null ? { favor: c.favor } : {}),
      act: c.action.type,
    };
  };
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

function resolveAttack(att, def, w, band, rng, t, events, custom = null) {
  const s = att.stats;
  const ws = (s.byWeapon[w.id] ??= { attacks: 0, hits: 0, damage: 0, kills: 0 });
  s.attacks++;
  ws.attacks++;
  att.ready = w;

  const ev = { t, type: 'attack', who: att.side, weapon: w.id, band };
  if (w.gripOf) ev.grip = w.gripOf;
  events.push(ev);
  // The crowd (the munus) cheers a blow swung up close.
  if (att.favor != null && band >= CLOSE && !F.isRanged(w)) cheer(att, custom.crowd.bold, custom);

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

  const loc = rng.weighted(F.locationEntries(att.tactics.target));
  ev.loc = loc;
  const acc =
    F.accuracy(att, w, band, loc) +
    (firstStrike ? 0.2 : 0) +
    (riposte ? F.RIPOSTE.accuracy : 0) +
    (att.cry ? BATTLE_CRIES[att.cry.kind].accuracy : 0) +
    (att.charging ? att.charging.accuracy : 0);
  const defense =
    F.passiveDefense(def) +
    F.actionDefense(def, w, band) +
    (def.cry ? BATTLE_CRIES[def.cry.kind].defense : 0) +
    (def.mount && F.isRanged(w) ? def.mount.moving ?? CHARGE.moving : 0);
  const pHit = F.clamp(acc - defense, 0.05, 0.95);
  // A trained first strike lands harder too; a weapon's `firstBlow` only first and surer.
  const firstPower = firstStrike && att.f.mods.firstStrike > 0;
  const mult =
    F.powerMult(att) * F.edgeOf(att, w) * (firstPower ? 1.3 : 1) * (riposte ? F.RIPOSTE.power : 1) * (att.charging ? att.charging.power : 1);
  if (att.charging) ev.charge = true;

  if (!rng.chance(pHit)) {
    if (band === REACH && w.slot === 'long') def.slipPast = w.id;
    // Attribute some misses to the shield (always in play against missiles).
    // Where shields wear out (the holmgang), every miss it's in play for
    // lands on it.
    const wears = def.shields != null;
    const blocked = F.shieldInPlay(def, band) && (wears || ((def.action.type === 'guard' || F.isRanged(w)) && rng.chance(0.6)));
    ev.outcome = blocked ? 'blocked' : 'miss';
    if (blocked) {
      def.stats.blocks++;
      if (w.foulsShield) {
        def.shieldFouled = true;
        ev.fouled = true;
      }
      if (wears) wearShield(def, w, band, mult, ev, custom);
    }
    return;
  }

  const { attack } = F.bestAttack(att, def, w, loc, band);
  const armor = def.f.armor[loc] ?? null;
  let covered = !!armor && rng.chance(armor.coverage);
  let gap = false;
  if (covered && attack.type === 'thrust' && rng.chance(F.gapChance(att, w, band))) {
    covered = false;
    gap = true;
  }
  // A `sunder` blow dents or splits the armor it lands on: it stops less of
  // this blow and of every later one there.
  const sundered = covered && !!w.sunder;
  const red = covered ? F.reduction(w, attack.type, armor) * F.armorLeft(def, w, loc) : 0;
  if (sundered) def.wear[loc] = Math.min(1, def.wear[loc] + w.sunder);
  let dmg = Math.round(attack.power * F.weaponEff(w, band) * mult * rng.range(0.8, 1.2) * (1 - red));
  // `proof` armor stops the first shot or arrow that would get through it.
  const proof = covered && dmg >= 6 && F.isRanged(w) && def.proofLeft[loc] > 0;
  if (proof) {
    def.proofLeft[loc]--;
    dmg = 0;
  }

  s.hits++;
  ws.hits++;
  s.damage += dmg;
  ws.damage += dmg;
  // The crowd (the munus) cheers the blood.
  if (att.favor != null) cheer(att, dmg * custom.crowd.blood, custom);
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
  if (proof) ev.proof = true;
  if (sundered) ev.sundered = true;

  if (dmg > 0) def.struck = true;
  const res = applyDamage(def, loc, dmg, rng, custom);
  Object.assign(ev, res);
  if (!def.dead && dmg > 0) {
    // A `bleed` wound that got through keeps bleeding.
    if (w.bleed && (!covered || dmg >= 6)) {
      def.bleedRate += w.bleed;
      ev.bleeding = true;
    }
    // A `knockdown` blow can knock them down: they lose their next action.
    if (w.knockdown && !def.stunNext && rng.chance(w.knockdown)) {
      def.stunNext = true;
      ev.knockedDown = true;
    }
  }
  // A charge (data/mounts.js) that lands can ride them down, armor or not.
  if (att.charging && !def.dead && !def.stunNext && rng.chance(att.charging.knockdown)) {
    def.stunNext = true;
    ev.knockedDown = true;
  }
  // A net (`entangles`) can tangle the target: they lose their next action.
  if (w.entangles && !def.dead && rng.chance(w.entangles)) {
    def.stunNext = true;
    ev.entangled = true;
  }
  // A blow landed in the clinch can throw them (F.CLINCH): they lose their next action too.
  if (band === GRAPPLE && !def.dead && !def.stunNext && rng.chance(F.throwChance(att))) {
    def.stunNext = true;
    ev.thrown = true;
  }
  if (def.dead) {
    // Killed, or out of the fight alive by a duel custom (applyDamage).
    def.deathCause ??= 'killed';
    if (def.deathCause === 'killed') ws.kills++;
    events.push({ t, type: 'death', who: def.side, cause: def.deathCause, by: w.id });
  }
}

/**
 * A blow a shield stopped, where shields wear out (the holmgang,
 * data/customs.js): it counts the weapon's heaviest blow, as hard as it would
 * have landed, and a shield that has stopped enough splits. The next is
 * taken up; the last gone, they fight on without (F.shieldUsable).
 */
function wearShield(def, w, band, mult, ev, custom) {
  let heaviest = 0;
  for (const a of w.attacks) heaviest = Math.max(heaviest, a.power);
  def.shieldWear += heaviest * F.weaponEff(w, band) * mult;
  if (def.shieldWear < custom.shieldToughness * def.f.shield.item.weight) return;
  def.shields--;
  def.shieldWear = 0;
  ev.split = true;
  ev.shieldsLeft = def.shields;
}

/**
 * A duel custom's way out for the badly hurt (data/customs.js): blood at its
 * line or below, they yield ('yielded'), or appeal to the crowd and are
 * spared ('missio') or killed ('iugula'). Null above it, and with no line.
 */
function beaten(c, custom) {
  if (custom.yieldAt && c.blood <= custom.yieldAt) return 'yielded';
  if (custom.appealAt && c.blood <= custom.appealAt) return c.favor >= custom.missio ? 'missio' : 'iugula';
  return null;
}

/** The crowd's favor (the munus), up or down by n, kept from 0 to its max. */
function cheer(c, n, custom) {
  c.favor = Math.max(0, Math.min(custom.crowd.max, c.favor + n));
}

/** A fighter still in it whom the crowd has come round to, or turned from (the munus). */
function crowdTurns(c, t, events, custom) {
  const now = c.favor >= custom.missio;
  if (c.dead || now === c.crowdWith) return;
  c.crowdWith = now;
  events.push({ t, type: 'crowd', who: c.side, with: now });
}

function applyDamage(def, loc, dmg, rng, custom = null) {
  const sev = F.severity(dmg);
  def.blood -= dmg;
  def.hurt[loc] += dmg;
  const before = def.wounds[loc];
  def.wounds[loc] = F.woundLevel(loc, def.hurt[loc]);
  let stunned = false;
  // A `steady` helmet keeps a heavy head blow from stunning.
  const steadied = loc === 'head' && dmg >= 12 && !!def.f.armor.head?.item.steady;
  if (loc === 'head' && dmg >= 12 && !steadied && rng.chance(0.6)) {
    def.stunNext = true;
    stunned = true;
  }
  const lethal = (loc === 'head' || loc === 'torso') && def.wounds[loc] >= 3;
  if (lethal || def.blood <= 0) def.dead = true;
  else if (custom) {
    // A duel custom puts them out alive: a new wound bad enough for first
    // blood, or blood low enough to yield. Or to appeal (the munus): out,
    // alive or not as the crowd decides.
    const cause = custom.wound && def.wounds[loc] > before && def.wounds[loc] >= custom.wound ? 'first blood' : beaten(def, custom);
    if (cause) {
      def.dead = true;
      def.deathCause = cause;
    }
  }
  const res = { sev, woundLevel: def.wounds[loc], woundUp: def.wounds[loc] > before, stunned, lethal };
  if (steadied) res.steadied = true;
  return res;
}

function doReload(c, t, events) {
  const w = c.action.weapon;
  c.reloadLeft[w.id] = Math.max(0, c.reloadLeft[w.id] - 1);
  if (c.reloadLeft[w.id] === 0) c.loaded[w.id] = true;
  events.push({ t, type: 'reload', who: c.side, weapon: w.id, done: c.loaded[w.id] });
}

/**
 * Charges (data/mounts.js): the range closes to the farthest a charger rides
 * to, and each lands its blow, unless the foe stands braced with a polearm:
 * then the horse shies and the rider is thrown. Either way they're on foot.
 */
function resolveCharges(fight, chargers, band, rng, t, events, custom) {
  const to = Math.max(band, ...chargers.map((c) => F.chargeBand(c.action.weapon)));
  for (const c of chargers) {
    const foe = c === fight.a ? fight.b : fight.a;
    const w = c.action.weapon;
    const ev = { t, type: 'charge', who: c.side, weapon: w.id, horse: c.mount.id, from: band, to };
    events.push(ev);
    const bonus = F.chargeBonus(c, w);
    const horse = c.mount;
    c.mount = null;
    if (c.dead || foe.dead) continue;
    const brace = F.braceChance(foe, horse);
    if (brace > 0 && rng.chance(brace)) {
      ev.braced = true;
      ev.by = foe.ready.id;
      c.stunNext = true;
      const res = applyDamage(c, 'torso', CHARGE.fall, rng, custom);
      ev.dmg = CHARGE.fall;
      if (c.dead) {
        c.deathCause ??= 'killed';
        events.push({ t, type: 'death', who: c.side, cause: c.deathCause, by: foe.ready.id });
      }
      Object.assign(ev, { woundUp: res.woundUp });
      continue;
    }
    c.charging = bonus;
    resolveAttack(c, foe, w, to, rng, t, events, custom);
    c.charging = null;
  }
  return to;
}

const dirOf = (act) => (act.type === 'advance' ? 1 : act.type === 'retreat' ? -1 : 0);
const clampBand = (x, floor) => Math.max(floor, Math.min(GRAPPLE, x));

function resolveMovement(a, b, band, rng, t, events) {
  // No giving ground (the holmgang): no stepping back past minBand.
  const floor = a.minBand ?? 0;
  const da = dirOf(a.action);
  const db = dirOf(b.action);
  if (da === 0 && db === 0) {
    // Past the point: a missed long-weapon blow lets the defender slip inside.
    const slipper = [a, b].find((c) => c.slipPast && c.action.closer);
    if (!slipper || !rng.chance(F.CLOSING.slip)) return band;
    events.push({ t, type: 'move', kind: 'slip', who: slipper.side, weapon: slipper.slipPast, from: band, to: band + 1 });
    return band + 1;
  }

  // Same direction: both close in, or both back off.
  if (da === db) {
    const to = clampBand(band + da, floor);
    if (to !== band) events.push({ t, type: 'move', kind: da > 0 ? 'both-close' : 'both-back', from: band, to });
    return to;
  }

  // Opposite directions: footwork contest. The pursuer has a slight edge.
  if (da !== 0 && db !== 0) {
    const adv = da > 0 ? a : b;
    const ret = da > 0 ? b : a;
    const advWins = rng.chance(F.pursuitChance(adv, ret));
    const to = clampBand(band + (advWins ? 1 : -1), floor);
    events.push({ t, type: 'move', kind: 'contest', who: adv.side, winner: advWins ? adv.side : ret.side, from: band, to });
    return to;
  }

  // One moves, the other stands.
  const mover = da !== 0 ? a : b;
  const other = mover === a ? b : a;
  const dir = da || db;
  const to = clampBand(band + dir, floor);
  if (to === band) return band;

  // A blow that lands can stop a rush into the clinch.
  if (to === GRAPPLE && mover.struck && rng.chance(F.CLOSING.stop)) {
    events.push({ t, type: 'move', kind: 'stopped', who: mover.side, ok: false, from: band, to: band });
    return band;
  }
  let kind = dir > 0 ? 'advance' : 'retreat';
  let p = F.stepChance(mover);
  if (band === GRAPPLE && dir < 0 && other.action.type !== 'recover' && other.action.type !== 'stagger') {
    // Breaking a clinch against someone who's holding on.
    kind = 'escape';
    p *= F.escapeChance(mover, other);
  }
  const ok = rng.chance(p);
  events.push({ t, type: 'move', kind, who: mover.side, ok, from: band, to: ok ? to : band });
  return ok ? to : band;
}

function endOfTick(c, t, events, custom = null) {
  if (c.dead) return;
  const sev = c.wounds.head + c.wounds.torso + c.wounds.arms + c.wounds.legs;
  if (sev > 0 || c.bleedRate > 0) {
    c.blood -= (sev * F.BLEED_PER_SEVERITY + c.bleedRate) * (c.f.bleedMult ?? 1);
    if (c.blood <= 0) {
      c.blood = 0;
      c.dead = true;
      c.deathCause = 'bled out';
      events.push({ t, type: 'death', who: c.side, cause: 'bled out' });
      return;
    }
    // Bled low enough, they yield (trial by combat), or appeal (the munus).
    const cause = custom ? beaten(c, custom) : null;
    if (cause) {
      c.dead = true;
      c.deathCause = cause;
      events.push({ t, type: 'death', who: c.side, cause });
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
