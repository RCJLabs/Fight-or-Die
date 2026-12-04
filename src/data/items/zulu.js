/**
 * Zulu item pool, c. 1816–1879. Field meanings are documented in samurai.js.
 *
 * Zulu warriors went to war without body armor; the shield was their
 * protection. The kit has no armor on purpose, and the passive and training
 * lean on speed and stamina instead.
 */
const C = 'zulu';

export const ZULU_ITEMS = [
  // ── Ranged ──────────────────────────────────────────────
  {
    id: 'isijula', name: 'Throwing spears', culture: C, kind: 'weapon', slot: 'ranged', tier: 1, cost: 2,
    hands: 1, weight: 1.5, bands: { far: 0.8, reach: 1 },
    attacks: [{ type: 'thrust', power: 21 }], accuracy: 0.53, speed: 6, stamina: 5, ammo: 3, reload: 0,
    note: 'Light spears thrown as the lines closed. Tradition credits Shaka with shifting the emphasis to the stabbing spear, but throwing spears stayed in use.',
  },
  {
    id: 'zulu-musket', name: 'Trade musket', culture: C, kind: 'weapon', slot: 'ranged', tier: 3, cost: 6,
    hands: 2, weight: 5, bands: { far: 1, reach: 0.6 },
    attacks: [{ type: 'thrust', power: 40 }], accuracy: 0.45, speed: 3, stamina: 3,
    ammo: 4, reload: 1, misfire: 0.15, penetration: 0.4,
    knockdown: 0.8,
    note: 'By 1879 many Zulu owned firearms, mostly old trade muskets, with little powder or training. Modern rifles were taken at Isandlwana. A flintlock or percussion musket loads faster than the older matchlocks.',
  },

  // ── Main weapons ────────────────────────────────────────
  {
    id: 'iklwa', name: 'Iklwa', culture: C, kind: 'weapon', slot: 'main', tier: 1, cost: 4,
    hands: 1, weight: 0.9, bands: { reach: 0.1, close: 1, grapple: 0.6 },
    attacks: [{ type: 'thrust', power: 22 }, { type: 'cut', power: 13 }], accuracy: 0.78, speed: 9, stamina: 6,
    gapFinding: 0.1,
    note: 'Short stabbing spear with a long broad blade, used underarm behind the shield. The name is said to imitate the sound of it being drawn out; that is tradition.',
  },
  {
    id: 'iwisa', name: 'Iwisa', culture: C, kind: 'weapon', slot: 'main', tier: 2, cost: 4,
    hands: 1, weight: 1, bands: { reach: 0.1, close: 1, grapple: 0.4 },
    attacks: [{ type: 'blunt', power: 28 }], accuracy: 0.77, speed: 9, stamina: 6,
    knockdown: 0.35,
    note: 'Knobkerrie: a hardwood club with a heavy knob, carried by almost every man and sometimes thrown.',
  },
  {
    id: 'isizenze', name: 'Isizenze', culture: C, kind: 'weapon', slot: 'main', tier: 3, cost: 6,
    hands: 1, weight: 1.3, bands: { reach: 0.2, close: 1, grapple: 0.3 },
    attacks: [{ type: 'cut', power: 32 }, { type: 'blunt', power: 22 }], accuracy: 0.77, speed: 8, stamina: 7,
    sunder: 0.4,
    note: 'Crescent-bladed war axe. Less common than the spear, and often a mark of status. The game lets its crescent edge split armor.',
  },

  // ── Shield ──────────────────────────────────────────────
  {
    id: 'isihlangu', name: 'Isihlangu', culture: C, kind: 'shield', slot: 'shield', tier: 1, cost: 3,
    block: 0.17, weight: 3,
    note: 'Tall cowhide war shield, up to about 1.5 m. Its edge could hook an enemy’s shield aside to open him to the iklwa.',
  },

  {
    id: 'white-shield', name: 'White war shield', culture: C, kind: 'shield', slot: 'shield', tier: 3, cost: 6,
    block: 0.25, weight: 3.5,
    shieldHook: 0.5,
    note: 'Shield colors marked a regiment; white shields went to married veteran regiments. Making it block better is game shorthand for the men behind it. Shaka is said to have drilled his men to hook the enemy shield aside with their own, then stab.',
  },

  // ── Training ────────────────────────────────────────────
  {
    id: 'stick-fighting', name: 'Stick fighting', culture: C, kind: 'perk', slot: 'perk', tier: 1, cost: 3,
    mods: { accuracy: 0.04 }, effect: '+4% accuracy.',
    note: 'Nguni boys spar with sticks from childhood, one hand to strike and one to parry. The practice continues today.',
  },
  {
    id: 'horns-of-the-buffalo', name: 'Horns of the buffalo', culture: C, kind: 'perk', slot: 'perk', tier: 2, cost: 4,
    mods: { power: 0.08, accuracy: 0.03 }, effect: '+8% damage, +3% accuracy.',
    note: 'The chest pins the enemy while the horns encircle. In a duel, it means closing from an angle.',
  },
  {
    id: 'ibutho-veteran', name: 'Ibutho veteran', culture: C, kind: 'perk', slot: 'perk', tier: 3, cost: 5,
    mods: { power: 0.1, defense: 0.09, staminaMax: 5 }, effect: '+10% damage, +9% defense, +5 max stamina.',
    note: 'Men served in age-set regiments, amabutho, bound to the king.',
  },
  {
    id: 'close-order-drill', name: 'Close-order drill', culture: C, kind: 'perk', slot: 'perk', tier: 3, cost: 5,
    mods: { defense: 0.09, block: 0.04 }, effect: '+9% defense, +4% shield block.',
    note: 'Shaka is credited with drilling regiments to fight shield to shield at close quarters. Much of his story comes from later, partisan sources.',
  },
];
