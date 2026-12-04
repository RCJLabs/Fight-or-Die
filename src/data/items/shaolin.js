/**
 * Shaolin monk item pool, Ming dynasty, c. 1500–1644. Field meanings are
 * documented in samurai.js.
 *
 * The Shaolin monastery in Henan was famous for its staff fighting by the
 * 16th century, and its monks went to war more than once, in the 1550s
 * against the wokou pirates on the coast. Shaolin boxing grew famous later;
 * the staff came first.
 */
const C = 'shaolin';

export const SHAOLIN_ITEMS = [
  // ── Ranged ──────────────────────────────────────────────
  {
    id: 'monk-crossbow', name: 'Crossbow', culture: C, kind: 'weapon', slot: 'ranged', tier: 1, cost: 4,
    hands: 2, weight: 3.5, bands: { far: 1, reach: 0.5 },
    attacks: [{ type: 'thrust', power: 30 }], accuracy: 0.58, speed: 3, stamina: 4, ammo: 8, reload: 1,
    penetration: 0.2,
    note: 'Crossbows were everywhere in Ming China. Nothing records monk soldiers carrying them; the game gives the monk a ranged weapon.',
  },

  // ── Polearms ────────────────────────────────────────────
  {
    id: 'shaolin-staff', name: 'Staff', culture: C, kind: 'weapon', slot: 'long', tier: 1, cost: 3,
    hands: 2, weight: 1.8, bands: { reach: 1, close: 0.9, grapple: 0.1 },
    attacks: [{ type: 'blunt', power: 21 }, { type: 'thrust', power: 13 }], accuracy: 0.76, speed: 9, stamina: 5,
    note: 'Shaolin’s own weapon. The general Yu Dayou went to the monastery in 1561 to see its staff fighting.',
  },
  {
    id: 'iron-staff', name: 'Iron-shod staff', culture: C, kind: 'weapon', slot: 'long', tier: 3, cost: 5,
    hands: 2, weight: 2.5, bands: { reach: 1, close: 0.9, grapple: 0.1 },
    attacks: [{ type: 'blunt', power: 29 }, { type: 'thrust', power: 15 }], accuracy: 0.76, speed: 8, stamina: 6,
    holdOff: 0.14,
    note: 'Staff with iron caps on its ends. The game makes it the heavier, harder-hitting staff.',
  },
  {
    id: 'monk-spear', name: 'Spear', culture: C, kind: 'weapon', slot: 'long', tier: 2, cost: 4,
    hands: 2, weight: 2.5, bands: { reach: 1, close: 0.6 },
    attacks: [{ type: 'thrust', power: 30 }], accuracy: 0.74, speed: 8, stamina: 6, gapFinding: 0.1, penetration: 0.15,
    holdOff: 0.07,
    note: 'The spear, called the king of weapons in Chinese martial writing.',
  },
  {
    id: 'monk-spade', name: 'Monk’s spade', culture: C, kind: 'weapon', slot: 'long', tier: 3, cost: 5,
    hands: 2, weight: 3, bands: { reach: 1, close: 0.9, grapple: 0.1 },
    attacks: [{ type: 'cut', power: 34 }, { type: 'blunt', power: 28 }], accuracy: 0.74, speed: 7, stamina: 7,
    holdOff: 0.14,
    note: 'Staff with a flat spade blade at one end and a crescent at the other. Its link with fighting monks comes mostly from fiction and later martial arts.',
  },

  // ── Main weapons ────────────────────────────────────────
  {
    id: 'monk-dao', name: 'Broadsword', culture: C, kind: 'weapon', slot: 'main', tier: 1, cost: 3,
    hands: 1, weight: 1.2, bands: { reach: 0.25, close: 1, grapple: 0.3 },
    attacks: [{ type: 'cut', power: 25 }, { type: 'thrust', power: 12 }], accuracy: 0.76, speed: 8, stamina: 6,
    note: 'Single-edged saber, the dāo, the common sword of Ming China.',
  },
  {
    id: 'short-staff', name: 'Short staff', culture: C, kind: 'weapon', slot: 'main', tier: 1, cost: 2,
    hands: 1, weight: 0.8, bands: { reach: 0.1, close: 1, grapple: 0.5 },
    attacks: [{ type: 'blunt', power: 20 }, { type: 'thrust', power: 10 }], accuracy: 0.8, speed: 10, stamina: 4,
    note: 'A short cudgel for close quarters. The game gives it to the monk as a sidearm.',
  },

  // ── Dagger ──────────────────────────────────────────────
  {
    id: 'shaolin-quan', name: 'Shaolin boxing', culture: C, kind: 'weapon', slot: 'dagger', tier: 1, cost: 2,
    hands: 1, weight: 0, bands: { close: 0.4, grapple: 1 },
    attacks: [{ type: 'blunt', power: 16 }], accuracy: 0.82, speed: 10, stamina: 4,
    note: 'Empty hands. Shaolin boxing is recorded from the late Ming and grew famous under the Qing; the game lets it fight in the clinch.',
  },

  // ── Armor ───────────────────────────────────────────────
  {
    id: 'monk-robe', name: 'Monk’s robe', culture: C, kind: 'armor', slot: 'torso', tier: 1, cost: 1,
    material: 'padded', coverage: 0.6, weight: 1.5,
    note: 'Layered cotton robe. Not armor at all; the game lets it soften a blow.',
  },
  {
    id: 'monk-cotton-armor', name: 'Cotton armor', culture: C, kind: 'armor', slot: 'torso', tier: 2, cost: 3,
    material: 'padded', coverage: 0.85, weight: 4,
    rank: 0.01,
    note: 'Quilted cotton coat of the kind Ming soldiers wore. Monks who went to war may have worn it; the record doesn’t say.',
  },

  // ── Training ────────────────────────────────────────────
  {
    id: 'staff-method', name: 'Shaolin staff method', culture: C, kind: 'perk', slot: 'perk', tier: 1, cost: 3,
    mods: { accuracy: 0.05 }, effect: '+5% accuracy.',
    note: 'Cheng Zongyou’s Exposition of the Original Shaolin Staff Method, from the early 1600s, sets out the monastery’s staff fighting in illustrated postures.',
  },
  {
    id: 'shuaijiao', name: 'Wrestling', culture: C, kind: 'perk', slot: 'perk', tier: 2, cost: 4,
    mods: { grapple: 0.1, takedown: 0.4, defense: 0.03 }, effect: '+3% defense. Clinch: +10% accuracy, +40% throw chance; better at holding or escaping it.',
    note: 'Chinese wrestling, shuāijiāo, is old and was practiced across the empire. The game lets the monk know it.',
  },
  {
    id: 'monk-soldiers', name: 'Monk soldiers', culture: C, kind: 'perk', slot: 'perk', tier: 2, cost: 4,
    mods: { power: 0.06, defense: 0.02 }, effect: '+6% damage, +2% defense.',
    note: 'In the 1550s monk soldiers, some from Shaolin, fought the wokou pirates raiding China’s southeast coast.',
  },
  {
    id: 'thirteen-monks', name: 'Thirteen monks', culture: C, kind: 'perk', slot: 'perk', tier: 3, cost: 5,
    mods: { power: 0.1, defense: 0.04 }, effect: '+10% damage, +4% defense.',
    note: 'A stele of 728 at the monastery records that its monks helped the future Emperor Taizong against Wang Shichong in 621. Legend made them thirteen monks armed with staffs.',
  },
];
