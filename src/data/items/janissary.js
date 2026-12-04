/**
 * Ottoman janissary item pool, c. 1450–1700. Field meanings are documented in samurai.js.
 *
 * Janissaries were the sultan's standing infantry and among the first to
 * field firearms in numbers. Most wore little armor; the armor here is
 * mostly cavalry gear, and the notes say so.
 */
const C = 'janissary';

export const JANISSARY_ITEMS = [
  // ── Ranged ──────────────────────────────────────────────
  {
    id: 'turkish-bow', name: 'Turkish bow', culture: C, kind: 'weapon', slot: 'ranged', tier: 1, cost: 4,
    hands: 2, weight: 1.2, bands: { far: 1, reach: 0.5 },
    attacks: [{ type: 'thrust', power: 23 }], accuracy: 0.55, speed: 6, stamina: 6, ammo: 10, reload: 0,
    note: 'Short composite bow famed for its range. Early janissaries were archers before they were musketeers.',
  },
  {
    id: 'tufek', name: 'Tüfek', culture: C, kind: 'weapon', slot: 'ranged', tier: 3, cost: 7,
    hands: 2, weight: 4.5, bands: { far: 1, reach: 0.6 },
    attacks: [{ type: 'thrust', power: 45 }], accuracy: 0.55, speed: 3, stamina: 3,
    ammo: 6, reload: 2, misfire: 0.1, penetration: 0.5,
    knockdown: 0.8,
    note: 'Long matchlock musket. Janissaries carried firearms from the mid-1400s, earlier than most European infantry.',
  },

  // ── Main weapons ────────────────────────────────────────
  {
    id: 'yatagan', name: 'Yatağan', culture: C, kind: 'weapon', slot: 'main', tier: 1, cost: 3,
    hands: 1, weight: 0.9, bands: { reach: 0.2, close: 1, grapple: 0.4 },
    attacks: [{ type: 'cut', power: 27 }, { type: 'thrust', power: 16 }], accuracy: 0.77, speed: 8, stamina: 6,
    note: 'Short forward-curving sword with no guard, the typical janissary sidearm from the 16th century.',
  },
  {
    id: 'bozdogan', name: 'Bozdoğan', culture: C, kind: 'weapon', slot: 'main', tier: 2, cost: 4,
    hands: 1, weight: 1.4, bands: { reach: 0.1, close: 1, grapple: 0.3 },
    attacks: [{ type: 'blunt', power: 28 }], accuracy: 0.73, speed: 7, stamina: 7,
    knockdown: 0.35,
    note: 'Flanged or ball-headed mace, also carried as a badge of command.',
  },
  {
    id: 'kilij', name: 'Kılıç', culture: C, kind: 'weapon', slot: 'main', tier: 3, cost: 6,
    hands: 1, weight: 1.3, bands: { reach: 0.25, close: 1, grapple: 0.3 },
    attacks: [{ type: 'cut', power: 32 }, { type: 'thrust', power: 16 }], accuracy: 0.77, speed: 8, stamina: 7,
    bleed: 5,
    note: 'Ottoman saber. The widened last third of the blade, the yelman, adds weight to the cut.',
  },

  // ── Dagger ──────────────────────────────────────────────
  {
    id: 'bicak', name: 'Bıçak', culture: C, kind: 'weapon', slot: 'dagger', tier: 1, cost: 2,
    hands: 1, weight: 0.3, bands: { close: 0.3, grapple: 1 },
    attacks: [{ type: 'thrust', power: 16 }, { type: 'cut', power: 12 }], accuracy: 0.8, speed: 9, stamina: 4,
    gapFinding: 0.12,
    note: 'Belt knife, often with a curved blade.',
  },

  // ── Shield ──────────────────────────────────────────────
  {
    id: 'kalkan', name: 'Kalkan', culture: C, kind: 'shield', slot: 'shield', tier: 1, cost: 3,
    block: 0.16, weight: 3,
    note: 'Round shield of cane coiled in a spiral and bound with silk or cotton thread. Light and springy.',
  },

  // ── Armor ───────────────────────────────────────────────
  {
    id: 'dolama', name: 'Dolama coat', culture: C, kind: 'armor', slot: 'torso', tier: 1, cost: 2,
    material: 'padded', coverage: 0.8, weight: 2.5,
    note: 'The janissary’s long uniform coat. Calling it padded armor is a liberty; it was cloth.',
  },
  {
    id: 'zirh-gomlek', name: 'Mail-and-plate shirt', culture: C, kind: 'armor', slot: 'torso', tier: 3, cost: 3,
    material: 'mail', coverage: 0.84, weight: 10,
    fitted: 0.5,
    note: 'Mail set with small plates on the chest. Mostly cavalry and officers’ armor; few janissaries wore it. Mail moves with the body.',
  },
  {
    id: 'chichak', name: 'Çiçak helmet', culture: C, kind: 'armor', slot: 'head', tier: 2, cost: 3,
    material: 'plate', coverage: 0.72, weight: 2,
    note: 'Helmet with a peak, sliding nasal bar and cheek pieces. A cavalry helmet; janissaries wore the tall felt börk.',
  },
  {
    id: 'kolcak', name: 'Kolçak', culture: C, kind: 'armor', slot: 'arms', tier: 2, cost: 3,
    material: 'plate', coverage: 0.65, weight: 1.5,
    note: 'Plate forearm guards, often decorated, worn by officers and horsemen.',
  },

  // ── Training ────────────────────────────────────────────
  {
    id: 'acemi-training', name: 'Acemi oğlan schooling', culture: C, kind: 'perk', slot: 'perk', tier: 1, cost: 3,
    mods: { staminaMax: 10, accuracy: 0.05 }, effect: '+10 max stamina, +5% accuracy.',
    note: 'Boys taken in the devşirme levy served years of labor and training before joining the corps.',
  },
  {
    id: 'volley-drill', name: 'Volley drill', culture: C, kind: 'perk', slot: 'perk', tier: 2, cost: 4,
    mods: { rangedAccuracy: 0.1 }, effect: '+10% ranged accuracy.',
    note: 'Some historians credit Ottoman infantry with rotating volley fire by the late 1500s. The evidence is debated.',
  },
  {
    id: 'orta-veteran', name: 'Orta veteran', culture: C, kind: 'perk', slot: 'perk', tier: 3, cost: 5,
    mods: { power: 0.1, staminaMax: 5 }, effect: '+10% damage, +5 max stamina.',
    note: 'The corps was organized in ortas that shared barracks, a cauldron and a lifelong identity.',
  },
];
