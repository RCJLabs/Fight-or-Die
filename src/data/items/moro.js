/**
 * Moro item pool, c. 1500–1900. Field meanings are documented in samurai.js.
 *
 * The Muslim peoples of Mindanao, Sulu and Palawan, whom the Spanish
 * called Moros, after the Moors. Their sultanates fought Spain for more
 * than three centuries, and the US Army in the 1900s.
 */
const C = 'moro';

export const MORO_ITEMS = [
  // ── Ranged ──────────────────────────────────────────────
  {
    id: 'moro-javelins', name: 'Throwing spears', culture: C, kind: 'weapon', slot: 'ranged', tier: 1, cost: 3,
    hands: 1, weight: 2, bands: { far: 0.8, reach: 1 },
    attacks: [{ type: 'thrust', power: 25 }], accuracy: 0.57, speed: 6, stamina: 6, ammo: 3, reload: 0,
    penetration: 0.1,
    note: 'Light spears to throw before closing in. The game gives the Moro a few.',
  },
  {
    id: 'moro-musket', name: 'Musket', culture: C, kind: 'weapon', slot: 'ranged', tier: 3, cost: 6,
    hands: 2, weight: 5, bands: { far: 1, reach: 0.6 },
    attacks: [{ type: 'thrust', power: 40 }], accuracy: 0.48, speed: 3, stamina: 3,
    ammo: 4, reload: 1, penetration: 0.4,
    knockdown: 0.8,
    note: 'Guns came to the sultanates by trade and capture, and their smiths cast bronze swivel guns, lantaka.',
  },

  // ── Polearm ─────────────────────────────────────────────
  {
    id: 'moro-spear', name: 'Spear', culture: C, kind: 'weapon', slot: 'long', tier: 1, cost: 3,
    hands: 1, weight: 2, bands: { reach: 1, close: 0.5 },
    attacks: [{ type: 'thrust', power: 21 }, { type: 'cut', power: 12 }], accuracy: 0.72, speed: 8, stamina: 6,
    gapFinding: 0.05,
    note: 'Spear with a broad iron head, used with a shield.',
  },

  // ── Main weapons ────────────────────────────────────────
  {
    id: 'kris', name: 'Kris', culture: C, kind: 'weapon', slot: 'main', tier: 1, cost: 3,
    hands: 1, weight: 1.1, bands: { reach: 0.2, close: 1, grapple: 0.35 },
    attacks: [{ type: 'cut', power: 25 }, { type: 'thrust', power: 20 }], accuracy: 0.78, speed: 8, stamina: 6,
    note: 'The Moro kris, or kalis: a sword-length blade, straight or wavy, longer and heavier than the daggers of Java. Made to cut as well as thrust.',
  },
  {
    id: 'barong', name: 'Barong', culture: C, kind: 'weapon', slot: 'main', tier: 2, cost: 4,
    hands: 1, weight: 1.2, bands: { reach: 0.15, close: 1, grapple: 0.3 },
    attacks: [{ type: 'cut', power: 33 }, { type: 'thrust', power: 10 }], accuracy: 0.77, speed: 8, stamina: 6,
    bleed: 4,
    note: 'Heavy leaf-shaped blade of the Tausug of Sulu, made to cut through in one blow.',
  },
  {
    id: 'kampilan', name: 'Kampilan', culture: C, kind: 'weapon', slot: 'main', tier: 3, cost: 5,
    hands: 1, weight: 1.8, bands: { reach: 0.5, close: 1, grapple: 0.1 },
    attacks: [{ type: 'cut', power: 40 }, { type: 'thrust', power: 15 }], accuracy: 0.75, speed: 7, stamina: 7,
    penetration: 0.1,
    bleed: 5,
    note: 'Long single-edged sword with a pronged tip, the war sword of the Maranao and Maguindanao. Its hilt takes two hands; the game lets it fight in one, with a shield. A heavy blade for long, deep cuts.',
  },

  // ── Dagger ──────────────────────────────────────────────
  {
    id: 'gunong', name: 'Gunong', culture: C, kind: 'weapon', slot: 'dagger', tier: 1, cost: 2,
    hands: 1, weight: 0.3, bands: { close: 0.3, grapple: 1 },
    attacks: [{ type: 'thrust', power: 17 }, { type: 'cut', power: 11 }], accuracy: 0.8, speed: 9, stamina: 4,
    gapFinding: 0.12,
    note: 'Small straight dagger, worn tucked in the waistband.',
  },

  // ── Shields ─────────────────────────────────────────────
  {
    id: 'taming', name: 'Taming', culture: C, kind: 'shield', slot: 'shield', tier: 1, cost: 2,
    block: 0.15, weight: 2.5,
    note: 'Round shield of wood or woven rattan.',
  },
  {
    id: 'kalasag', name: 'Kalasag', culture: C, kind: 'shield', slot: 'shield', tier: 1, cost: 3,
    block: 0.19, weight: 4.5,
    note: 'Tall, narrow wooden shield, carved and painted, that covers most of the body.',
  },

  // ── Armor ───────────────────────────────────────────────
  {
    id: 'moro-jacket', name: 'Padded jacket', culture: C, kind: 'armor', slot: 'torso', tier: 1, cost: 2,
    material: 'padded', coverage: 0.82, weight: 3,
    note: 'Quilted cloth jacket, worn alone or under mail.',
  },
  {
    id: 'baju-lamina', name: 'Plate-and-mail coat', culture: C, kind: 'armor', slot: 'torso', tier: 3, cost: 6,
    material: 'mail', coverage: 0.88, weight: 8.5,
    fitted: 0.5,
    note: 'Coat of brass or carabao-horn plates joined with mail, worn by datus and their warriors. Plates joined with mail move with the body.',
  },
  {
    id: 'moro-helmet', name: 'Brass helmet', culture: C, kind: 'armor', slot: 'head', tier: 2, cost: 3,
    material: 'bronze', coverage: 0.7, weight: 2,
    note: 'Brass helmet copied from the Spanish morion, often with a mail curtain. The game counts brass as bronze.',
  },

  // ── Training ────────────────────────────────────────────
  {
    id: 'silat', name: 'Silat', culture: C, kind: 'perk', slot: 'perk', tier: 1, cost: 3,
    mods: { accuracy: 0.05 }, effect: '+5% accuracy.',
    note: 'The Tausug and their neighbors practice silat, the fighting art shared across the Malay world.',
  },
  {
    id: 'sea-raiders', name: 'Sea raiders', culture: C, kind: 'perk', slot: 'perk', tier: 2, cost: 4,
    mods: { power: 0.04, accuracy: 0.03 }, effect: '+4% damage, +3% accuracy.',
    note: 'Iranun and Tausug fleets raided the coasts of the Philippines and beyond in the 18th and 19th centuries.',
  },
  {
    id: 'datu-retinue', name: 'Datu’s retinue', culture: C, kind: 'perk', slot: 'perk', tier: 3, cost: 5,
    mods: { power: 0.1, defense: 0.04 }, effect: '+10% damage, +4% defense.',
    note: 'A datu led his own followers to war. The sultanates of Sulu and Maguindanao held off Spain for more than three centuries.',
  },
];
