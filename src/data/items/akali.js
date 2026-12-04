/**
 * Akali item pool, c. 1700–1849. Field meanings are documented in samurai.js.
 *
 * The Akalis, or Nihangs: Sikh warriors in blue, the shock troops of the
 * misls and of Ranjit Singh's Sikh Empire, which fell to Britain in 1849.
 */
const C = 'akali';

export const AKALI_ITEMS = [
  // ── Ranged ──────────────────────────────────────────────
  {
    id: 'chakram', name: 'Chakram', culture: C, kind: 'weapon', slot: 'ranged', tier: 1, cost: 3,
    hands: 1, weight: 0.4, bands: { far: 0.6, reach: 1 },
    attacks: [{ type: 'cut', power: 21 }], accuracy: 0.56, speed: 7, stamina: 5, ammo: 4, reload: 0,
    note: 'Flat steel ring sharpened on its outer edge, thrown with a spin. Akalis carried several on their tall turbans.',
  },
  {
    id: 'akali-matchlock', name: 'Matchlock', culture: C, kind: 'weapon', slot: 'ranged', tier: 3, cost: 6,
    hands: 2, weight: 4.5, bands: { far: 1, reach: 0.6 },
    attacks: [{ type: 'thrust', power: 44 }], accuracy: 0.54, speed: 3, stamina: 3,
    ammo: 6, reload: 2, misfire: 0.1, penetration: 0.45,
    knockdown: 0.8,
    note: 'Long Indian matchlock. Ranjit Singh’s infantry later carried flintlocks, drilled by European officers.',
  },

  // ── Polearm ─────────────────────────────────────────────
  {
    id: 'barchha', name: 'Barchha', culture: C, kind: 'weapon', slot: 'long', tier: 1, cost: 3,
    hands: 2, weight: 2.5, bands: { reach: 1, close: 0.5 },
    attacks: [{ type: 'thrust', power: 23 }], accuracy: 0.71, speed: 8, stamina: 6,
    note: 'Spear with a long steel head, used on foot and on horseback.',
  },

  // ── Main weapons ────────────────────────────────────────
  {
    id: 'tulwar', name: 'Tulwar', culture: C, kind: 'weapon', slot: 'main', tier: 1, cost: 4,
    hands: 1, weight: 1.1, bands: { reach: 0.25, close: 1, grapple: 0.3 },
    attacks: [{ type: 'cut', power: 27 }, { type: 'thrust', power: 12 }], accuracy: 0.76, speed: 8, stamina: 6,
    note: 'The curved sword of north India, and the commonest Sikh sword.',
  },
  {
    id: 'akali-khanda', name: 'Khanda', culture: C, kind: 'weapon', slot: 'main', tier: 2, cost: 4,
    hands: 1, weight: 1.4, bands: { reach: 0.3, close: 1, grapple: 0.2 },
    attacks: [{ type: 'cut', power: 31 }, { type: 'thrust', power: 6 }], accuracy: 0.72, speed: 7, stamina: 8,
    bleed: 2,
    note: 'Broad, straight, double-edged sword, widening toward the tip.',
  },
  {
    id: 'gurj', name: 'Gurj', culture: C, kind: 'weapon', slot: 'main', tier: 3, cost: 5,
    hands: 1, weight: 2, bands: { reach: 0.15, close: 1, grapple: 0.3 },
    attacks: [{ type: 'blunt', power: 32 }], accuracy: 0.72, speed: 7, stamina: 7,
    sunder: 0.4,
    note: 'Steel mace with a flanged or spiked head, of the Persian and Mughal kind. Flanges concentrate the blow to dent and split armor.',
  },

  // ── Dagger ──────────────────────────────────────────────
  {
    id: 'akali-katar', name: 'Katar', culture: C, kind: 'weapon', slot: 'dagger', tier: 1, cost: 2,
    hands: 1, weight: 0.6, bands: { close: 0.4, grapple: 1 },
    attacks: [{ type: 'thrust', power: 20 }], accuracy: 0.78, speed: 9, stamina: 5,
    gapFinding: 0.2, penetration: 0.15,
    note: 'Punch dagger gripped by a crossbar, so the blade drives straight from the fist.',
  },

  // ── Shield ──────────────────────────────────────────────
  {
    id: 'akali-dhal', name: 'Dhal', culture: C, kind: 'shield', slot: 'shield', tier: 1, cost: 3,
    block: 0.19, weight: 3,
    note: 'Round shield of hide or steel with four bosses.',
  },

  // ── Armor ───────────────────────────────────────────────
  {
    id: 'dastar-bunga', name: 'Dastar bunga', culture: C, kind: 'armor', slot: 'head', tier: 1, cost: 2,
    material: 'padded', coverage: 0.72, weight: 1.5,
    note: 'The towering Akali turban, wound round steel quoits and chains that also guard the head.',
  },
  {
    id: 'akali-mail', name: 'Mail shirt', culture: C, kind: 'armor', slot: 'torso', tier: 2, cost: 3,
    material: 'mail', coverage: 0.86, weight: 8,
    note: 'Mail of riveted rings, worn by Sikh horsemen. Many Akalis went without.',
  },
  {
    id: 'char-aina', name: 'Char aina', culture: C, kind: 'armor', slot: 'torso', tier: 3, cost: 6,
    material: 'plate', coverage: 0.84, weight: 10,
    proof: true,
    note: '“Four mirrors”: steel plates on the chest, back and sides, worn over mail. The game counts the whole as plate, and lets its steel plates turn the first shot.',
  },

  // ── Training ────────────────────────────────────────────
  {
    id: 'gatka', name: 'Gatka', culture: C, kind: 'perk', slot: 'perk', tier: 1, cost: 3,
    mods: { accuracy: 0.05 }, effect: '+5% accuracy.',
    note: 'The Sikh martial art, in which wooden sticks stand in for swords.',
  },
  {
    id: 'misl-raiders', name: 'Misl raiders', culture: C, kind: 'perk', slot: 'perk', tier: 2, cost: 4,
    mods: { power: 0.04, mobility: 0.05 }, effect: '+4% damage, better footwork (+2% dodge).',
    note: 'In the 18th century the Sikh confederacies, the misls, fought the Afghan invaders as light horsemen who struck and rode away.',
  },
  {
    id: 'khalsa-army', name: 'Khalsa army', culture: C, kind: 'perk', slot: 'perk', tier: 3, cost: 5,
    mods: { power: 0.1, defense: 0.04 }, effect: '+10% damage, +4% defense.',
    note: 'Ranjit Singh’s army, drilled by European officers from 1822. Britain beat it only in two hard-fought wars, in 1845–46 and 1848–49.',
  },
];
