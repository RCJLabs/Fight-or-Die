/**
 * Inca item pool, c. 1438–1533. Field meanings are documented in samurai.js.
 * `entangles` (the bolas) is documented in gladiator.js.
 *
 * Inca armies were huge levies from across the Andes, armed with bronze,
 * stone and wood and protected by quilted cotton.
 */
const C = 'inca';

export const INCA_ITEMS = [
  // ── Ranged ──────────────────────────────────────────────
  {
    id: 'waraka', name: 'Warak’a', culture: C, kind: 'weapon', slot: 'ranged', tier: 1, cost: 3,
    hands: 2, weight: 0.4, bands: { far: 1, reach: 0.3 },
    attacks: [{ type: 'blunt', power: 20 }], accuracy: 0.52, speed: 6, stamina: 5, ammo: 14, reload: 0,
    note: 'Woven llama-wool sling. Spanish chroniclers wrote that its stones could break a sword or kill a horse.',
  },
  {
    id: 'liwi', name: 'Liwi bolas', culture: C, kind: 'weapon', slot: 'ranged', tier: 2, cost: 3,
    hands: 1, weight: 1, bands: { far: 0.6, reach: 1, close: 0.4 },
    attacks: [{ type: 'blunt', power: 14 }], accuracy: 0.6, speed: 7, stamina: 5, ammo: 4, reload: 0,
    entangles: 0.6,
    knockdown: 0.5,
    note: 'Stones on cords, thrown to wrap around legs. Used for hunting, and against Spanish horses.',
  },

  // ── Polearm ─────────────────────────────────────────────
  {
    id: 'chuki', name: 'Chuki', culture: C, kind: 'weapon', slot: 'long', tier: 1, cost: 3,
    hands: 2, weight: 2.2, bands: { reach: 1, close: 0.5 },
    attacks: [{ type: 'thrust', power: 21 }], accuracy: 0.71, speed: 8, stamina: 6,
    note: 'Long spear with a fire-hardened or bronze point.',
  },

  // ── Main weapons ────────────────────────────────────────
  {
    id: 'champi', name: 'Champi', culture: C, kind: 'weapon', slot: 'main', tier: 1, cost: 4,
    hands: 1, weight: 1.5, bands: { reach: 0.15, close: 1, grapple: 0.3 },
    attacks: [{ type: 'blunt', power: 25 }], accuracy: 0.73, speed: 7, stamina: 7,
    note: 'Mace with a star-shaped head of bronze or stone, the signature Inca weapon.',
  },
  {
    id: 'macana', name: 'Macana', culture: C, kind: 'weapon', slot: 'main', tier: 2, cost: 5,
    hands: 2, weight: 2, bands: { reach: 0.45, close: 1, grapple: 0.1 },
    attacks: [{ type: 'blunt', power: 44 }, { type: 'cut', power: 17 }], accuracy: 0.77, speed: 7, stamina: 7,
    knockdown: 0.35,
    note: 'Two-handed sword-shaped club of hard palm wood. The Spanish used the name for many Native clubs.',
  },
  {
    id: 'inca-axe', name: 'Bronze battle axe', culture: C, kind: 'weapon', slot: 'main', tier: 3, cost: 6,
    hands: 1, weight: 1.4, bands: { reach: 0.2, close: 1, grapple: 0.3 },
    attacks: [{ type: 'cut', power: 35 }, { type: 'blunt', power: 24 }], accuracy: 0.77, speed: 7, stamina: 7,
    penetration: 0.3,
    sunder: 0.4,
    note: 'Crescent or T-shaped bronze head. Inca smiths alloyed tin bronze at state workshops.',
  },

  // ── Shield ──────────────────────────────────────────────
  {
    id: 'inca-shield', name: 'Pullqanqa', culture: C, kind: 'shield', slot: 'shield', tier: 1, cost: 3,
    block: 0.16, weight: 2.5,
    note: 'Shield of wood or cane covered with cotton or hide, hung with a cloth skirt.',
  },

  // ── Armor ───────────────────────────────────────────────
  {
    id: 'inca-quilt', name: 'Quilted cotton tunic', culture: C, kind: 'armor', slot: 'torso', tier: 1, cost: 3,
    material: 'padded', coverage: 0.88, weight: 3.5,
    note: 'Thick quilted cotton, like the Mexica ichcahuipilli. Tunics with tocapu patterns marked rank.',
  },
  {
    id: 'inca-helm', name: 'Cane helmet', culture: C, kind: 'armor', slot: 'head', tier: 1, cost: 2,
    material: 'padded', coverage: 0.7, weight: 1,
    note: 'Helmet of woven cane or wood. Nobles wore copper or bronze ones.',
  },
  {
    id: 'inca-bronze-helm', name: 'Bronze helmet', culture: C, kind: 'armor', slot: 'head', tier: 3, cost: 4,
    material: 'bronze', coverage: 0.72, weight: 2,
    steady: true,
    note: 'Metal helmets were for the nobility and commanders. The game says a metal helmet keeps a head blow from stunning.',
  },

  // ── Training ────────────────────────────────────────────
  {
    id: 'warachikuy', name: 'Warachikuy', culture: C, kind: 'perk', slot: 'perk', tier: 1, cost: 3,
    mods: { accuracy: 0.03, staminaMax: 5 }, effect: '+3% accuracy, +5 max stamina.',
    note: 'Coming-of-age trials for noble youths in Cusco: races, fasts and mock battles.',
  },
  {
    id: 'chaski', name: 'Chaski runner', culture: C, kind: 'perk', slot: 'perk', tier: 2, cost: 4,
    mods: { mobility: 0.05, staminaMax: 5 }, effect: 'Better footwork (+2% dodge), +5 max stamina.',
    note: 'Relay runners on the road network carried messages hundreds of kilometres a day.',
  },
  {
    id: 'royal-guard', name: 'Royal guard', culture: C, kind: 'perk', slot: 'perk', tier: 3, cost: 5,
    mods: { power: 0.1, staminaMax: 10 }, effect: '+10% damage, +10 max stamina.',
    note: 'Elite troops drawn from the Inca nobility guarded the Sapa Inca.',
  },
];
