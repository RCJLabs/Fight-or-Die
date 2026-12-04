/**
 * Agojie item pool, c. 1700–1892. Field meanings are documented in samurai.js.
 *
 * The women soldiers of the Kingdom of Dahomey, in today's Benin, who
 * fought for its kings until the French conquest of 1892–94. They wore
 * tunics and cartridge belts, not armor.
 */
const C = 'agojie';

export const AGOJIE_ITEMS = [
  // ── Ranged ──────────────────────────────────────────────
  {
    id: 'agojie-bow', name: 'Bow', culture: C, kind: 'weapon', slot: 'ranged', tier: 1, cost: 3,
    hands: 2, weight: 1, bands: { far: 1, reach: 0.5 },
    attacks: [{ type: 'thrust', power: 19 }], accuracy: 0.54, speed: 7, stamina: 5, ammo: 10, reload: 0,
    note: 'Archers were one of the corps, but by the 1800s most of the women carried guns.',
  },
  {
    id: 'agojie-musket', name: 'Trade musket', culture: C, kind: 'weapon', slot: 'ranged', tier: 2, cost: 5,
    hands: 2, weight: 5, bands: { far: 1, reach: 0.6 },
    attacks: [{ type: 'thrust', power: 36 }], accuracy: 0.5, speed: 3, stamina: 3,
    ammo: 5, reload: 1, misfire: 0.15, penetration: 0.35,
    knockdown: 0.6,
    note: 'Flintlock bought from European traders on the coast. Most of the corps were musketeers.',
  },
  {
    id: 'agojie-rifle', name: 'Repeating rifle', culture: C, kind: 'weapon', slot: 'ranged', tier: 3, cost: 8,
    hands: 2, weight: 4, bands: { far: 1, reach: 0.7 },
    attacks: [{ type: 'thrust', power: 38 }], accuracy: 0.54, speed: 4, stamina: 3, ammo: 8, reload: 1,
    penetration: 0.4,
    knockdown: 0.8,
    note: 'Before the war with France, King Béhanzin bought repeating rifles, Winchesters among them, from German traders.',
  },

  // ── Main weapons ────────────────────────────────────────
  {
    id: 'agojie-cutlass', name: 'Cutlass', culture: C, kind: 'weapon', slot: 'main', tier: 1, cost: 3,
    hands: 1, weight: 1.1, bands: { reach: 0.2, close: 1, grapple: 0.3 },
    attacks: [{ type: 'cut', power: 27 }, { type: 'thrust', power: 13 }], accuracy: 0.76, speed: 9, stamina: 6,
    note: 'Short heavy blade, of trade or local make, carried with the musket.',
  },
  {
    id: 'agojie-club', name: 'War club', culture: C, kind: 'weapon', slot: 'main', tier: 2, cost: 4,
    hands: 1, weight: 1.2, bands: { reach: 0.1, close: 1, grapple: 0.4 },
    attacks: [{ type: 'blunt', power: 28 }], accuracy: 0.76, speed: 8, stamina: 6,
    knockdown: 0.18,
    note: 'Carved wooden war club.',
  },
  {
    id: 'agojie-razor', name: 'Razor', culture: C, kind: 'weapon', slot: 'main', tier: 3, cost: 5,
    hands: 2, weight: 2, bands: { reach: 0.4, close: 1, grapple: 0.1 },
    attacks: [{ type: 'cut', power: 40 }, { type: 'thrust', power: 8 }], accuracy: 0.74, speed: 6, stamina: 8,
    bleed: 5,
    note: 'The “reapers”, nyekplehento, carried huge folding razors: accounts give the blade as anything from 45 to 90 cm. The game makes it two-handed.',
  },

  // ── Dagger ──────────────────────────────────────────────
  {
    id: 'agojie-knife', name: 'Knife', culture: C, kind: 'weapon', slot: 'dagger', tier: 1, cost: 2,
    hands: 1, weight: 0.3, bands: { close: 0.3, grapple: 1 },
    attacks: [{ type: 'thrust', power: 16 }, { type: 'cut', power: 13 }], accuracy: 0.8, speed: 9, stamina: 4,
    gapFinding: 0.1,
    note: 'Fighting knife worn at the belt.',
  },

  // ── Armor ───────────────────────────────────────────────
  {
    id: 'agojie-tunic', name: 'Tunic', culture: C, kind: 'armor', slot: 'torso', tier: 1, cost: 1,
    material: 'padded', coverage: 0.6, weight: 1,
    note: 'The uniform: a sleeveless tunic, knee-length shorts and a cartridge belt. It is not armor; the game lets the cloth turn a little.',
  },

  // ── Training ────────────────────────────────────────────
  {
    id: 'thorn-drill', name: 'Thorn-wall drill', culture: C, kind: 'perk', slot: 'perk', tier: 1, cost: 3,
    mods: { accuracy: 0.02, mobility: 0.05 }, effect: '+2% accuracy, better footwork (+2% dodge).',
    note: 'In 1861 a missionary watched them storm a wall of thorny acacia barefoot, as practice for assaulting towns.',
  },
  {
    id: 'hand-to-hand', name: 'Hand to hand', culture: C, kind: 'perk', slot: 'perk', tier: 2, cost: 4,
    mods: { defense: 0.04, grapple: 0.1, takedown: 0.3 }, effect: '+4% defense. Clinch: +10% accuracy, +30% throw chance; better at holding or escaping it.',
    note: 'In 1892 at Adegon they met a French bayonet charge hand to hand; a French marine wrote that they flung themselves on the bayonets.',
  },
  {
    id: 'gbeto', name: 'Gbeto', culture: C, kind: 'perk', slot: 'perk', tier: 3, cost: 5,
    mods: { power: 0.1, rangedAccuracy: 0.05, defense: 0.08 }, effect: '+10% damage, +5% ranged accuracy, +8% defense.',
    note: 'The elephant hunters, a corps of their own. Some historians think the women soldiers began with them.',
  },
];
