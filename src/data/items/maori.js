/**
 * Māori item pool, c. 1500–1840. Field meanings are documented in samurai.js.
 *
 * Māori fought without shields or rigid armor, with hardwood and stone
 * weapons used at close range and great footwork. Muskets arrived with
 * European traders and drove the intertribal Musket Wars (c. 1807–1842).
 */
const C = 'maori';

export const MAORI_ITEMS = [
  // ── Ranged ──────────────────────────────────────────────
  {
    id: 'kotaha', name: 'Kōtaha', culture: C, kind: 'weapon', slot: 'ranged', tier: 1, cost: 2,
    hands: 1, weight: 1, bands: { far: 1, reach: 0.5 },
    attacks: [{ type: 'thrust', power: 18 }], accuracy: 0.5, speed: 6, stamina: 5, ammo: 3, reload: 0,
    note: 'A whip-like throwing stick that hurled long darts, used mostly against fortified pā. Using it in a duel is a stretch.',
  },
  {
    id: 'maori-musket', name: 'Musket', culture: C, kind: 'weapon', slot: 'ranged', tier: 3, cost: 6,
    hands: 2, weight: 5, bands: { far: 1, reach: 0.6 },
    attacks: [{ type: 'thrust', power: 40 }], accuracy: 0.48, speed: 3, stamina: 3,
    ammo: 4, reload: 1, misfire: 0.15, penetration: 0.4,
    knockdown: 0.8,
    note: 'Traded muskets transformed Māori warfare in the Musket Wars, c. 1807–1842, one of the deadliest periods in New Zealand’s history. A flintlock loads faster than the older matchlocks.',
  },

  // ── Polearms ────────────────────────────────────────────
  {
    id: 'taiaha', name: 'Taiaha', culture: C, kind: 'weapon', slot: 'long', tier: 1, cost: 3,
    hands: 2, weight: 1.8, bands: { reach: 1, close: 0.9 },
    attacks: [{ type: 'blunt', power: 22 }, { type: 'thrust', power: 13 }], accuracy: 0.74, speed: 8, stamina: 6,
    note: 'Hardwood staff with a flat striking blade at one end and a carved tongue at the other. Its use relied on fast footwork and feints.',
  },
  {
    id: 'tewhatewha', name: 'Tewhatewha', culture: C, kind: 'weapon', slot: 'long', tier: 2, cost: 4,
    hands: 2, weight: 2.2, bands: { reach: 1, close: 0.7 },
    attacks: [{ type: 'blunt', power: 27 }], accuracy: 0.72, speed: 7, stamina: 7,
    knockdown: 0.18,
    note: 'Long staff with an axe-shaped head, struck with the heavy straight edge. Also used by leaders to signal.',
  },

  // ── Main weapons ────────────────────────────────────────
  {
    id: 'patu', name: 'Patu', culture: C, kind: 'weapon', slot: 'main', tier: 1, cost: 3,
    hands: 1, weight: 0.8, bands: { close: 1, grapple: 0.7 },
    attacks: [{ type: 'blunt', power: 22 }, { type: 'thrust', power: 12 }], accuracy: 0.8, speed: 10, stamina: 5,
    note: 'Short flat club, driven point-first at the temple, jaw or ribs.',
  },
  {
    id: 'wahaika', name: 'Wahaika', culture: C, kind: 'weapon', slot: 'main', tier: 2, cost: 4,
    hands: 1, weight: 0.9, bands: { close: 1, grapple: 0.6 },
    attacks: [{ type: 'blunt', power: 24 }, { type: 'cut', power: 14 }], accuracy: 0.79, speed: 9, stamina: 5,
    knockdown: 0.18,
    note: 'Wooden patu with a notch on the back edge for catching an opponent’s weapon.',
  },
  {
    id: 'mere-pounamu', name: 'Mere pounamu', culture: C, kind: 'weapon', slot: 'main', tier: 3, cost: 6,
    hands: 1, weight: 1, bands: { close: 1, grapple: 0.7 },
    attacks: [{ type: 'blunt', power: 32 }, { type: 'thrust', power: 16 }], accuracy: 0.81, speed: 10, stamina: 5,
    firstBlow: true,
    note: 'Patu of greenstone (nephrite), the most prized weapon. Named, handed down through generations, and treasured to this day. It was used with a short, quick jab to the head or ribs; the game makes its first blow a first strike.',
  },

  // ── Armor ───────────────────────────────────────────────
  {
    id: 'pake', name: 'Pākē cloak', culture: C, kind: 'armor', slot: 'torso', tier: 1, cost: 1,
    material: 'padded', coverage: 0.6, weight: 1.5,
    note: 'Rough flax rain cape. It could soak up a glancing blow, but counting it as armor is a liberty.',
  },
  {
    id: 'kahu-kuri', name: 'Kahu kurī', culture: C, kind: 'armor', slot: 'torso', tier: 3, cost: 5,
    material: 'padded', coverage: 0.8, weight: 2.5,
    rank: 0.03,
    note: 'Dog-skin cloak, the most prestigious garment a chief could own. Thick and heavy, but treating it as battle armor is a liberty. The game says the rank it showed made its wearer harder to hit.',
  },

  // ── Training ────────────────────────────────────────────
  {
    id: 'mau-rakau', name: 'Mau rākau', culture: C, kind: 'perk', slot: 'perk', tier: 1, cost: 3,
    mods: { accuracy: 0.04 }, effect: '+4% accuracy.',
    note: 'The art of weapons, taught in schools of war (whare tū taua). It is still practised and taught today.',
  },
  {
    id: 'peruperu', name: 'Peruperu', culture: C, kind: 'perk', slot: 'perk', tier: 2, cost: 4,
    mods: { power: 0.06, staminaMax: 5 }, effect: '+6% damage, +5 max stamina.',
    note: 'A war haka with weapons, performed before battle to steel the party and unsettle the enemy.',
  },
  {
    id: 'toa', name: 'Toa', culture: C, kind: 'perk', slot: 'perk', tier: 3, cost: 5,
    mods: { defense: 0.15, power: 0.03 }, effect: '+15% defense, +3% damage.',
    note: 'A proven warrior. Without shields, a toa survived on reading the opponent and moving out of the blow.',
  },
];
