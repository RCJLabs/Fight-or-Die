/**
 * What a piece of gear adds in a fight, for the bots' shopping (bot.js).
 *
 * A build's fight strength is the damage it deals per tick over the damage
 * it takes, against the field: every warrior's iconic build (builds.js),
 * weighted by how much of a fight happens at each range
 * (BOT_RULES.valueBands).
 *   Dealt  at each range, the best of the build's weapons there, by the
 *          engine's expectedDamage against each iconic build. Missile
 *          weapons count less with few shots (BOT_RULES.valueAmmo), but
 *          a shot counts in full whatever its reload: fights are short
 *          and a gun starts loaded. Spread over its reload, as
 *          expectedDamage spreads it, a gun ranked below a bow it beats;
 *          ★ and ★★★ missile weapons in drafted round-8 builds ranked
 *          wrong in 28 of 90 clear pairs that way, 6 of 90 this way.
 *          A melee weapon counts BOT_RULES.valueSpeed more or less for
 *          each point of speed above or below 8, since the faster blow
 *          lands first.
 *   Taken  each iconic build's best weapon at that range, through the
 *          build's armor (bestAttack), past its dodge (carried weight) and
 *          its shield, as expectedDamage counts them, but without its 5–95%
 *          bounds on the chance to hit, which seldom bind: so damage taken
 *          is linear in dodge and block, and each piece of armor sums up
 *          to three numbers.
 * Signature effects that neither counts (hold off, parry, first blow,
 * proof, steady, shield hook) multiply strength by their
 * measured worth (BOT_RULES.signatureValue); knockdown, bleed and sunder
 * are in expectedDamage, fitted and rank in dodge.
 * A swap or upgrade is worth the relative change in strength (gearGain), so
 * a star is worth what it adds to that item: +12% damage on a weapon used
 * at the build's main range, a little more coverage on a helmet.
 *
 * Left out so values can be cached per item and stars: perks, relics,
 * synergies and drill (only the warrior's passive counts toward dodge),
 * stamina, weapon speed and guarding. Pure and deterministic; the caches
 * last for the process, since items don't change. The Godot port reads
 * them from godot/data/gear-values.json (gearTables) rather than work them
 * out, which would slow its first drafts.
 */
import { BOT_RULES } from '../data/bots.js';
import { BANDS, GEAR_SLOTS, GRAPPLE, LOCATIONS, MAX_QUALITY, QUALITY_BONUS, WEAPON_SLOTS } from '../data/constants.js';
import { ALL_ITEMS, ITEMS } from '../data/items/index.js';
import { MATERIALS } from '../data/materials.js';
import { WARRIORS, WARRIOR_IDS } from '../data/warriors.js';
import { iconicBuild } from './builds.js';
import { createCombatant } from './combat.js';
import { deriveFighter, gripWeapon, itemWeight, scaleWeapon, ZERO_MODS } from './fighter.js';
import * as F from './formulas.js';

/** A fighter with no gear and no bonuses: the field's weapons are picked against it, and it carries the item being valued. */
function blank() {
  const c = createCombatant(deriveFighter({ warriorId: WARRIOR_IDS[0], loadout: {} }), 'a');
  c.f.mods = { ...ZERO_MODS };
  return c;
}

let field = null;

/**
 * The iconic builds, each with its best weapon at each range (against a
 * blank fighter) and what that weapon brings: accuracy over the locations it
 * aims at, the multiplier on its damage, and the share of a shield's block
 * that counts against it. Built on first use.
 */
function getField() {
  if (field) return field;
  const neutral = blank();
  const refs = WARRIOR_IDS.map((id) => {
    const c = createCombatant(deriveFighter(iconicBuild(id)), 'b');
    const entries = F.locationEntries(c.tactics.target);
    let total = 0;
    for (const [, wt] of entries) total += wt;
    const lam = entries.map(([, wt]) => wt / total);
    const bands = BANDS.map((_, b) => {
      const best = F.bestWeapon(c, neutral, b);
      if (!best) return null;
      const { w } = best;
      let acc = 0;
      for (let l = 0; l < LOCATIONS.length; l++) acc += lam[l] * F.accuracy(c, w, b, LOCATIONS[l]);
      let k = F.weaponEff(w, b) * F.powerMult(c) * F.edgeOf(c, w);
      if (F.isRanged(w)) k *= 1 - (w.misfire ?? 0);
      let shield = 0;
      if (b !== GRAPPLE) {
        shield = F.isRanged(w) ? 1.5 : F.SHIELD.passiveMelee * (w.hands === 2 ? F.SHIELD.vsTwoHanded : 1) * (1 - (w.hooksShield ?? 0));
      }
      return { w, acc, k, shield };
    });
    return { c, lam, bands };
  });
  field = { neutral, refs };
  return field;
}

/** itemId → [, q1, q2, q3] cached values. */
const offense = new Map();

/** Damage per tick an item (at q stars) deals at each range, averaged over the field. */
function offenseOf(id, q) {
  let byQ = offense.get(id);
  if (!byQ) offense.set(id, (byQ = []));
  let v = byQ[q];
  if (v) return v;
  const { refs } = getField();
  const att = blank();
  const w = scaleWeapon(ITEMS[id], q);
  // An alternate grip counts where it beats the full weapon.
  const g = w.grip ? gripWeapon(w) : null;
  let ammo = 1;
  if (F.isRanged(w)) {
    att.ammo[w.id] = w.ammo ?? 0;
    ammo = Math.min(1, (w.ammo ?? 0) / BOT_RULES.valueAmmo);
  }
  v = new Float64Array(BANDS.length);
  for (let b = 0; b < BANDS.length; b++) {
    let s = 0;
    for (const r of refs) s += g ? Math.max(F.expectedDamage(att, r.c, w, b), F.expectedDamage(att, r.c, g, b)) : F.expectedDamage(att, r.c, w, b);
    // expectedDamage spreads a shot over its reload; this counts it in full.
    v[b] = (s / refs.length) * ammo * (1 + (w.reload ?? 0));
    if (!F.isRanged(w)) v[b] *= 1 + BOT_RULES.valueSpeed * (w.speed - 8);
  }
  byQ[q] = v;
  return v;
}

/** itemId → [, q1, q2, q3] cached values; '' for no armor at a location. */
const armorHits = new Map();

/**
 * Damage per tick the field does at `loc` through this armor (null: none),
 * summed over its iconic builds and ranges as [base, perDodge, perBlock]:
 * the damage taken there is base − dodge × perDodge − block × perBlock.
 */
function armorOf(entry, loc) {
  const id = entry ? entry.id : '';
  const q = entry ? entry.q : 0;
  let byQ = armorHits.get(id);
  if (!byQ) armorHits.set(id, (byQ = []));
  const v = byQ[q];
  if (v) return v[LOCATIONS.indexOf(loc)];
  const { refs } = getField();
  const def = blank();
  if (entry) {
    const it = ITEMS[entry.id];
    def.f.armor[loc] = {
      item: it,
      q: entry.q,
      material: MATERIALS[it.material],
      coverage: Math.min(0.98, it.coverage + QUALITY_BONUS.coverage * (entry.q - 1)),
    };
  }
  // No armor does the same at every location but for how often each is
  // aimed at, so it's kept per location; armor is only ever at its own.
  const W = BOT_RULES.valueBands;
  const out = LOCATIONS.map((l, li) => {
    if (entry && l !== loc) return null;
    const sums = new Float64Array(3);
    for (let i = 0; i < refs.length; i++) {
      for (let b = 0; b < BANDS.length; b++) {
        const rb = refs[i].bands[b];
        if (!rb) continue;
        const h = ((W[b] * rb.k) / refs.length) * refs[i].lam[li] * F.bestAttack(refs[i].c, def, rb.w, l, b).exp;
        sums[0] += rb.acc * h;
        sums[1] += h;
        sums[2] += rb.shield * h;
      }
    }
    return sums;
  });
  // The scratch fighter is kept with the values, since the Godot port
  // caches bestAttack by fighter.
  out.def = def;
  byQ[q] = out;
  return out[LOCATIONS.indexOf(loc)];
}

const passives = new Map();

/** The warrior's passive mods over zero: all of its bonuses that a loadout alone tells. */
function passiveMods(warriorId) {
  let m = passives.get(warriorId);
  if (m) return m;
  m = { ...ZERO_MODS };
  for (const [k, x] of Object.entries(WARRIORS[warriorId].passive.mods ?? {})) m[k] = (m[k] ?? 0) + x;
  passives.set(warriorId, m);
  return m;
}

/** A one-handed melee weapon to hold a shield with (bot.js shieldHand). */
function shieldHand(loadout) {
  for (const slot of WEAPON_SLOTS) {
    const e = loadout[slot];
    if (e && slot !== 'ranged' && ITEMS[e.id].hands === 1) return true;
  }
  return false;
}

/**
 * { dealt, taken }: damage per tick the loadout deals and takes against the
 * field. extra: { power, defense } on top, as drill gives.
 */
export function strength(loadout, warriorId, extra = null) {
  const W = BOT_RULES.valueBands;
  let dealt = 0;
  for (let b = 0; b < BANDS.length; b++) {
    let best = 0;
    for (const slot of WEAPON_SLOTS) {
      const e = loadout[slot];
      if (!e) continue;
      const x = offenseOf(e.id, e.q)[b];
      if (x > best) best = x;
    }
    dealt += W[b] * best;
  }
  const pm = passiveMods(warriorId);
  const shieldOn = !!loadout.shield && shieldHand(loadout);
  const SV = BOT_RULES.signatureValue;
  let weight = 0;
  let rank = 0;
  // Signature effects the rest doesn't count, at their measured worth.
  let sig = 1;
  for (const slot of GEAR_SLOTS) {
    const e = loadout[slot];
    if (!e) continue;
    const it = ITEMS[e.id];
    weight += itemWeight(it);
    rank += it.rank ?? 0;
    if (slot === 'shield' && !shieldOn) continue;
    for (const key in SV) if (it[key] !== undefined) sig *= 1 + SV[key] * Number(it[key]);
  }
  let dodge = Math.max(0, 0.12 - (weight * F.weightBurden({ mods: pm })) / 250) + F.FOOTWORK_DODGE * pm.mobility + pm.defense + rank;
  if (extra) {
    dodge += extra.defense;
    sig *= 1 + extra.power;
  }
  const sh = shieldOn ? ITEMS[loadout.shield.id].block + QUALITY_BONUS.block * (loadout.shield.q - 1) + pm.block : 0;
  let taken = 0;
  for (const loc of LOCATIONS) {
    const a = armorOf(loadout[loc] ?? null, loc);
    taken += a[0] - dodge * a[1] - sh * a[2];
  }
  return { dealt: dealt * sig, taken };
}

/**
 * Every cached value, for the Godot port (export-godot.js writes it to
 * godot/data/gear-values.json): offense[id][q - 1] for weapons,
 * armor[id][q - 1] for armor, none[location] for no armor there.
 */
export function gearTables() {
  const qs = Array.from({ length: MAX_QUALITY }, (_, i) => i + 1);
  const offense = {};
  const armor = {};
  const none = {};
  for (const it of ALL_ITEMS) {
    if (it.kind === 'weapon') offense[it.id] = qs.map((q) => Array.from(offenseOf(it.id, q)));
    if (it.kind === 'armor') armor[it.id] = qs.map((q) => Array.from(armorOf({ id: it.id, q }, it.slot)));
  }
  for (const loc of LOCATIONS) none[loc] = Array.from(armorOf(null, loc));
  return { offense, armor, none };
}

/**
 * The relative change in the run's fight strength (dealt ÷ taken) from
 * putting `entry` ({ id, q }, or null for nothing) in `slot`: 0.05 = 5%
 * stronger. `now`: the run's strength, if the caller has it.
 */
export function gearGain(run, slot, entry, now = strength(run.loadout, run.warriorId)) {
  const next = strength({ ...run.loadout, [slot]: entry }, run.warriorId);
  if (now.dealt <= 0 || next.taken <= 0) return next.dealt > 0 ? 1 : 0;
  return (next.dealt * now.taken) / (now.dealt * next.taken) - 1;
}
