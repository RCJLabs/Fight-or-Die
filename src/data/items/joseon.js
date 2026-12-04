/**
 * Joseon item pool, c. 1400–1650. Field meanings are documented in samurai.js.
 *
 * Korea under the Joseon kings. The Imjin War (1592–98), when Japan invaded
 * and Ming China came to Korea's aid, reshaped its army: it took up Ming
 * close-combat drill and the matchlock.
 */
const C = 'joseon';

export const JOSEON_ITEMS = [
  // ── Ranged ──────────────────────────────────────────────
  {
    id: 'gakgung', name: 'Gakgung', culture: C, kind: 'weapon', slot: 'ranged', tier: 1, cost: 4,
    hands: 2, weight: 1, bands: { far: 1, reach: 0.4 },
    attacks: [{ type: 'thrust', power: 22 }], accuracy: 0.57, speed: 7, stamina: 5, ammo: 10, reload: 0,
    note: 'Small, strongly recurved bow of water-buffalo horn, bamboo, wood and sinew. Archery was the Korean soldier’s first skill.',
  },
  {
    id: 'pyeonjeon', name: 'Pyeonjeon', culture: C, kind: 'weapon', slot: 'ranged', tier: 2, cost: 4,
    hands: 2, weight: 1.2, bands: { far: 1, reach: 0.3 },
    attacks: [{ type: 'thrust', power: 20 }], accuracy: 0.6, speed: 6, stamina: 6, ammo: 12, reload: 0,
    penetration: 0.15,
    bleed: 1,
    note: '“Baby arrows”: short darts shot through a half-tube laid along the bow. They flew farther and faster than a full arrow, and the enemy could not shoot them back.',
  },
  {
    id: 'jochong', name: 'Jochong', culture: C, kind: 'weapon', slot: 'ranged', tier: 3, cost: 7,
    hands: 2, weight: 4, bands: { far: 1, reach: 0.6 },
    attacks: [{ type: 'thrust', power: 44 }], accuracy: 0.54, speed: 3, stamina: 3,
    ammo: 6, reload: 2, misfire: 0.1, penetration: 0.45,
    knockdown: 0.8,
    note: 'Matchlock musket. Korea began making them during the Imjin War, from captured Japanese guns and with the help of Japanese prisoners.',
  },

  // ── Polearms ────────────────────────────────────────────
  {
    id: 'dangpa', name: 'Dangpa', culture: C, kind: 'weapon', slot: 'long', tier: 1, cost: 3,
    hands: 2, weight: 2.5, bands: { reach: 1, close: 0.6 },
    attacks: [{ type: 'thrust', power: 21 }, { type: 'cut', power: 10 }], accuracy: 0.72, speed: 7, stamina: 7,
    note: 'Trident from the Ming general Qi Jiguang’s manual, taken into Korea’s Muyejebo of 1598 to hold off Japanese swordsmen.',
  },
  {
    id: 'pyeongon', name: 'Pyeongon', culture: C, kind: 'weapon', slot: 'long', tier: 2, cost: 4,
    hands: 2, weight: 2.5, bands: { reach: 0.8, close: 1 },
    attacks: [{ type: 'blunt', power: 29 }], accuracy: 0.66, speed: 6, stamina: 8,
    knockdown: 0.35,
    note: 'Long flail: a short iron-bound striker chained to a staff, used on foot and from horseback. It is recorded only in the manuals of the 1700s; the game lets the earlier soldier have it.',
  },

  // ── Main weapons ────────────────────────────────────────
  {
    id: 'hwando', name: 'Hwando', culture: C, kind: 'weapon', slot: 'main', tier: 1, cost: 3,
    hands: 1, weight: 1.1, bands: { reach: 0.25, close: 1, grapple: 0.3 },
    attacks: [{ type: 'cut', power: 25 }, { type: 'thrust', power: 13 }], accuracy: 0.76, speed: 8, stamina: 6,
    note: 'The Joseon army’s single-edged sword, worn from the belt.',
  },
  {
    id: 'ssangsudo', name: 'Ssangsudo', culture: C, kind: 'weapon', slot: 'main', tier: 3, cost: 5,
    hands: 2, weight: 2, bands: { reach: 0.5, close: 1, grapple: 0.1 },
    attacks: [{ type: 'cut', power: 40 }, { type: 'thrust', power: 22 }], accuracy: 0.75, speed: 6, stamina: 8,
    holdOff: 0.14,
    note: 'Two-handed long sword, from the Japanese long sword by way of the Ming. Its drill is one of the six skills of the Muyejebo of 1598. The game lets its length keep men off.',
  },

  // ── Shield ──────────────────────────────────────────────
  {
    id: 'deungpae', name: 'Deungpae', culture: C, kind: 'shield', slot: 'shield', tier: 1, cost: 2,
    block: 0.16, weight: 2.5,
    note: 'Round shield of woven rattan, from the same Ming manual.',
  },

  // ── Armor ───────────────────────────────────────────────
  {
    id: 'joseon-coat', name: 'Quilted coat', culture: C, kind: 'armor', slot: 'torso', tier: 1, cost: 2,
    material: 'padded', coverage: 0.82, weight: 3,
    note: 'Soldiers without a brigandine fought in quilted cotton coats.',
  },
  {
    id: 'dujeong-gap', name: 'Dujeong-gap', culture: C, kind: 'armor', slot: 'torso', tier: 2, cost: 5,
    material: 'lamellar', coverage: 0.88, weight: 7,
    rank: 0.01,
    note: 'Brigandine: iron plates inside a cloth coat, held by rivets whose heads show outside, brass on officers’ coats. Most that survive are later than this soldier; the game counts it as lamellar.',
  },
  {
    id: 'tugu', name: 'Tugu', culture: C, kind: 'armor', slot: 'head', tier: 1, cost: 3,
    material: 'plate', coverage: 0.7, weight: 2,
    note: 'Iron helmet with a tall plume, and cloth flaps over the ears and neck.',
  },

  // ── Training ────────────────────────────────────────────
  {
    id: 'mugwa', name: 'Mugwa', culture: C, kind: 'perk', slot: 'perk', tier: 1, cost: 3,
    mods: { rangedAccuracy: 0.06, accuracy: 0.02 }, effect: '+6% ranged accuracy, +2% accuracy.',
    note: 'The military examinations. Archery on foot and on horseback was at their heart.',
  },
  {
    id: 'muyejebo', name: 'Muyejebo', culture: C, kind: 'perk', slot: 'perk', tier: 2, cost: 4,
    mods: { accuracy: 0.03, defense: 0.03 }, effect: '+3% accuracy, +3% defense.',
    note: 'Korea’s manual of six close-combat skills, compiled in 1598 from Ming drill after the first Japanese invasion.',
  },
  {
    id: 'uibyeong', name: 'Uibyeong', culture: C, kind: 'perk', slot: 'perk', tier: 3, cost: 5,
    mods: { power: 0.1, defense: 0.03 }, effect: '+10% damage, +3% defense.',
    note: 'The “righteous armies”: volunteer bands raised by scholars, monks and local men when the royal army broke in 1592.',
  },
];
