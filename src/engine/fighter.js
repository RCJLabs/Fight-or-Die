import { GEAR_SLOTS, QUALITY_BONUS } from '../data/constants.js';
import { ITEMS } from '../data/items/index.js';
import { MATERIALS } from '../data/materials.js';
import { DEFAULT_TACTICS } from '../data/tactics.js';
import { WARRIORS } from '../data/warriors.js';

const ZERO_MODS = {
  rangedAccuracy: 0,
  firstStrike: 0,
  grapple: 0,
  gapFinding: 0,
  staminaMax: 0,
  weightPenalty: 0,
  defense: 0,
  mobility: 0,
};

function addMods(target, mods = {}) {
  for (const [k, v] of Object.entries(mods)) target[k] = (target[k] ?? 0) + v;
}

function scaleWeapon(item, q) {
  const k = q - 1;
  return {
    ...item,
    q,
    accuracy: item.accuracy + QUALITY_BONUS.accuracy * k,
    attacks: item.attacks.map((a) => ({ ...a, power: a.power * (1 + QUALITY_BONUS.power * k) })),
  };
}

/**
 * Turn a Build (plain JSON) into the derived stats combat works with.
 * Pure: no fight state lives here.
 */
export function deriveFighter(build) {
  const warrior = WARRIORS[build.warriorId];
  if (!warrior) throw new Error(`Unknown warrior: ${build.warriorId}`);

  const mods = { ...ZERO_MODS };
  addMods(mods, warrior.passive.mods);
  for (const perkId of build.perks ?? []) addMods(mods, ITEMS[perkId]?.mods);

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
    weight += item.weight;
    if (item.kind === 'weapon') {
      weapons.push(scaleWeapon(item, q));
    } else if (item.kind === 'armor') {
      armor[item.slot] = {
        item,
        q,
        material: MATERIALS[item.material],
        coverage: Math.min(0.98, item.coverage + QUALITY_BONUS.coverage * (q - 1)),
      };
    } else if (item.kind === 'shield') {
      shield = { item, q, block: item.block + QUALITY_BONUS.block * (q - 1) };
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
    tactics: { ...DEFAULT_TACTICS, ...build.tactics },
    staminaMax: 100 + mods.staminaMax,
    // Stamina cost multiplier from carried weight. 25 kg ≈ 1.5× before perks.
    weightMult: 1 + (weight / 50) * Math.max(0.2, 1 + mods.weightPenalty),
    // Footwork: used for range contests and escaping a clinch.
    baseMobility: 1 - weight / 50 + mods.mobility,
  };
}
