import { DRILL, GEAR_SLOTS, QUALITY_BONUS } from '../data/constants.js';
import { ARENAS } from '../data/arenas.js';
import { ITEMS } from '../data/items/index.js';
import { MATERIALS } from '../data/materials.js';
import { ORDERS } from '../data/orders.js';
import { SUPPLIES } from '../data/supplies.js';
import { synergyStatus } from '../data/synergies.js';
import { TEAM_BY_ID } from '../data/teams.js';
import { DEFAULT_TACTICS } from '../data/tactics.js';
import { WARRIORS } from '../data/warriors.js';
import { weightBurden } from './formulas.js';

export const ZERO_MODS = {
  accuracy: 0, // all attacks
  rangedAccuracy: 0,
  power: 0, // damage multiplier, additive (+0.1 = +10%)
  firstStrike: 0,
  grapple: 0, // accuracy in the clinch, and holding or escaping it
  takedown: 0, // added chance that a blow landed in the clinch throws them
  gapFinding: 0,
  staminaMax: 0,
  weightPenalty: 0,
  defense: 0,
  mobility: 0,
  coverage: 0, // added to every armor piece
  block: 0, // added to the shield
  ammo: 0, // added to every ranged weapon
};

function addMods(target, mods = {}) {
  for (const [k, v] of Object.entries(mods)) target[k] = (target[k] ?? 0) + v;
}

/**
 * An item's alternate grip (`grip` in the data: half-swording a longsword,
 * a poleaxe gripped short): a second profile the fighter carries beside
 * the first, with its own bands and attacks, its gapFinding and accuracy
 * added to the weapon's. It drops `holdOff` and `firstBlow`, which belong
 * to the full-length weapon. Combat picks whichever is better at a range.
 * `gripOf` names it, for the log.
 */
export function gripWeapon(w) {
  const { grip: g, holdOff, firstBlow, ...rest } = w;
  const k = w.q - 1;
  return {
    ...rest,
    gripOf: g.name,
    bands: g.bands,
    attacks: g.attacks.map((a) => ({ ...a, power: a.power * (1 + QUALITY_BONUS.power * k) })),
    accuracy: w.accuracy + (g.accuracy ?? 0),
    gapFinding: (w.gapFinding ?? 0) + (g.gapFinding ?? 0),
  };
}

export function scaleWeapon(item, q) {
  const k = q - 1;
  return {
    ...item,
    q,
    accuracy: item.accuracy + QUALITY_BONUS.accuracy * k,
    attacks: item.attacks.map((a) => ({ ...a, power: a.power * (1 + QUALITY_BONUS.power * k) })),
  };
}

/** The weight an item counts for: less the share a `fitted` signature takes off. */
export const itemWeight = (item) => item.weight * (1 - (item.fitted ?? 0));

export function totalWeight(build) {
  let w = 0;
  for (const slot of GEAR_SLOTS) {
    const e = build.loadout[slot];
    if (e) w += itemWeight(ITEMS[e.id]);
  }
  return w;
}

/** Synergy progress for a build (used by the shop UI and by deriveFighter). */
export function buildSynergies(build) {
  const warrior = WARRIORS[build.warriorId];
  return synergyStatus(
    { warriorId: build.warriorId, loadout: build.loadout, perks: build.perks ?? [], weight: totalWeight(build) },
    warrior.culture,
  );
}

/**
 * Turn a Build (plain JSON) into the derived stats combat works with.
 * Pure: no fight state lives here. arenaId: the battlefield (data/arenas.js),
 * whose effects apply on top of the build. foeMods: what the opponent's
 * battle order does to this fighter (data/orders.js `foe`).
 */
export function deriveFighter(build, arenaId = null, foeMods = null) {
  const warrior = WARRIORS[build.warriorId];
  if (!warrior) throw new Error(`Unknown warrior: ${build.warriorId}`);

  const synergies = buildSynergies(build).filter((s) => s.active);
  const mods = { ...ZERO_MODS };
  addMods(mods, warrior.passive.mods);
  for (const perkId of build.perks ?? []) addMods(mods, ITEMS[perkId]?.mods);
  for (const relicId of build.relics ?? []) addMods(mods, ITEMS[relicId]?.mods);
  for (let i = 0; i < (build.drill ?? 0); i++) addMods(mods, DRILL.mods);
  for (const s of synergies) addMods(mods, s.mods);
  // Team synergies (Duo: data/teams.js), worked out from both partners'
  // builds before the fight (duo.js withTeam).
  for (const id of build.team ?? []) {
    if (!TEAM_BY_ID[id]) throw new Error(`Unknown team synergy: ${id}`);
    addMods(mods, TEAM_BY_ID[id].mods);
  }
  if (build.order && !ORDERS[build.order]) throw new Error(`Unknown order: ${build.order}`);
  if (build.order) addMods(mods, ORDERS[build.order].mods);
  // Weather gear (a supply's `arena`) works only on its battlefield.
  let supplyMisfire = 0;
  for (const id of build.supplies ?? []) {
    const s = SUPPLIES[id];
    if (!s) throw new Error(`Unknown supply: ${id}`);
    if (s.arena && s.arena !== arenaId) continue;
    addMods(mods, s.mods);
    supplyMisfire += s.misfire ?? 0;
  }
  const arena = arenaId ? ARENAS[arenaId] : null;
  if (arenaId && !arena) throw new Error(`Unknown arena: ${arenaId}`);
  if (arena) addMods(mods, arena.mods);
  if (foeMods) addMods(mods, foeMods);

  const weapons = [];
  const armor = {};
  let shield = null;
  let weight = 0;

  for (const slot of GEAR_SLOTS) {
    const entry = build.loadout[slot];
    if (!entry) continue;
    const item = ITEMS[entry.id];
    if (!item) throw new Error(`Unknown item: ${entry.id}`);
    const q = entry.q ?? 1;
    weight += itemWeight(item);
    // `rank`: blows at the wearer land less.
    if (item.rank) mods.defense += item.rank;
    if (item.kind === 'weapon') {
      const w = scaleWeapon(item, q);
      if (w.slot === 'ranged') w.ammo = (w.ammo ?? 0) + mods.ammo;
      if (arena?.misfire && w.misfire) w.misfire = Math.min(0.9, w.misfire + arena.misfire);
      if (supplyMisfire && w.misfire) w.misfire = Math.max(0, w.misfire + supplyMisfire);
      if (arena?.slotAccuracy?.[w.slot]) w.accuracy += arena.slotAccuracy[w.slot];
      weapons.push(w);
      if (w.grip) weapons.push(gripWeapon(w));
    } else if (item.kind === 'armor') {
      armor[item.slot] = {
        item,
        q,
        material: MATERIALS[item.material],
        coverage: Math.min(0.98, item.coverage + QUALITY_BONUS.coverage * (q - 1) + mods.coverage),
      };
    } else if (item.kind === 'shield') {
      shield = { item, q, block: item.block + QUALITY_BONUS.block * (q - 1) + mods.block };
    }
  }
  // A `shieldHook` shield hooks the opponent's aside, so blows with a
  // one-handed weapon (the shield still in hand) get past more of it.
  if (shield?.item.shieldHook) {
    for (const w of weapons) {
      if (w.hands === 1 && w.slot !== 'ranged') w.hooksShield = 1 - (1 - (w.hooksShield ?? 0)) * (1 - shield.item.shieldHook);
    }
  }

  return {
    warrior,
    name: warrior.name,
    weapons,
    armor,
    shield,
    weight,
    mods,
    synergies: synergies.map((s) => s.id),
    tactics: { ...DEFAULT_TACTICS, ...build.tactics },
    staminaMax: 100 + mods.staminaMax,
    // Stamina cost multiplier from carried weight. 25 kg ≈ 1.5× before perks.
    weightMult: 1 + (weight / 50) * weightBurden({ mods }),
    // Footwork: used for range contests and escaping a clinch.
    baseMobility: 1 - weight / 50 + mods.mobility,
    // Only on a battlefield that speeds bleeding (data/arenas.js `bleed`).
    ...(arena?.bleed ? { bleedMult: arena.bleed } : {}),
  };
}
