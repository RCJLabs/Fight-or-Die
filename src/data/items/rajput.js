/**
 * Rajput item pool, c. 1200–1700, weighted to the 16th–17th centuries.
 * Field meanings are documented in samurai.js.
 *
 * Several weapons here (the pata, the bagh nakh) are shared across the
 * subcontinent and most closely tied to neighbors such as the Marathas.
 * Their notes say so.
 */
const C = 'rajput';

export const RAJPUT_ITEMS = [
  // ── Ranged ──────────────────────────────────────────────
  {
    id: 'kaman', name: 'Kamān', culture: C, kind: 'weapon', slot: 'ranged', tier: 1, cost: 4,
    hands: 2, weight: 1.3, bands: { far: 1, reach: 0.4 },
    attacks: [{ type: 'thrust', power: 22 }], accuracy: 0.55, speed: 6, stamina: 6, ammo: 10, reload: 0,
    note: 'Composite bow of horn, wood and sinew, often lacquered and painted.',
  },
  {
    id: 'toradar', name: 'Toradar', culture: C, kind: 'weapon', slot: 'ranged', tier: 3, cost: 6,
    hands: 2, weight: 4.5, bands: { far: 1, reach: 0.6 },
    attacks: [{ type: 'thrust', power: 44 }], accuracy: 0.54, speed: 3, stamina: 3,
    ammo: 6, reload: 2, misfire: 0.1, penetration: 0.45,
    knockdown: 0.8,
    note: 'South Asian matchlock with a slender stock. Firearms spread across India after Babur’s victory at Panipat in 1526.',
  },

  // ── Polearm ─────────────────────────────────────────────
  {
    id: 'bhala', name: 'Bhālā', culture: C, kind: 'weapon', slot: 'long', tier: 1, cost: 3,
    hands: 1, weight: 2, bands: { reach: 1, close: 0.5 },
    attacks: [{ type: 'thrust', power: 21 }, { type: 'cut', power: 12 }], accuracy: 0.71, speed: 8, stamina: 6,
    gapFinding: 0.05,
    note: 'Spear with a long steel head, used on foot and from horseback.',
  },

  // ── Main weapons ────────────────────────────────────────
  {
    id: 'khanda', name: 'Khanda', culture: C, kind: 'weapon', slot: 'main', tier: 1, cost: 4,
    hands: 1, weight: 1.4, bands: { reach: 0.3, close: 1, grapple: 0.2 },
    attacks: [{ type: 'cut', power: 30 }, { type: 'thrust', power: 6 }], accuracy: 0.72, speed: 7, stamina: 8,
    note: 'Broad straight sword widening toward a blunt tip, made for cutting. A Rajput emblem, still carried in ceremony.',
  },
  {
    id: 'talwar', name: 'Talwar', culture: C, kind: 'weapon', slot: 'main', tier: 2, cost: 4,
    hands: 1, weight: 1.1, bands: { reach: 0.25, close: 1, grapple: 0.3 },
    attacks: [{ type: 'cut', power: 27 }, { type: 'thrust', power: 12 }], accuracy: 0.76, speed: 8, stamina: 6,
    bleed: 2,
    note: 'Curved saber with a disc pommel that locks the hand. The common sword of north India.',
  },
  {
    id: 'pata', name: 'Pata', culture: C, kind: 'weapon', slot: 'main', tier: 3, cost: 6,
    hands: 1, weight: 1.8, bands: { reach: 0.5, close: 1, grapple: 0.1 },
    attacks: [{ type: 'thrust', power: 30 }, { type: 'cut', power: 22 }], accuracy: 0.75, speed: 7, stamina: 7,
    parry: 0.12,
    note: 'Long blade fixed to a steel gauntlet. Most associated with the Marathas, but carried by Rajputs too. The gauntlet guards the hand and forearm.',
  },

  // ── Daggers ─────────────────────────────────────────────
  {
    id: 'katar', name: 'Katar', culture: C, kind: 'weapon', slot: 'dagger', tier: 1, cost: 3,
    hands: 1, weight: 0.6, bands: { close: 0.4, grapple: 1 },
    attacks: [{ type: 'thrust', power: 20 }], accuracy: 0.78, speed: 9, stamina: 5,
    gapFinding: 0.2, penetration: 0.15,
    note: 'Punch dagger with an H-shaped grip and a thickened point for driving through mail.',
  },
  {
    id: 'bagh-nakh', name: 'Bagh nakh', culture: C, kind: 'weapon', slot: 'dagger', tier: 2, cost: 3,
    hands: 1, weight: 0.2, bands: { grapple: 1 },
    attacks: [{ type: 'cut', power: 20 }], accuracy: 0.84, speed: 10, stamina: 4,
    bleed: 2,
    note: '“Tiger claws” hidden in the hand. Famous from Shivaji’s killing of Afzal Khan in 1659, a Maratha story.',
  },

  // ── Shield ──────────────────────────────────────────────
  {
    id: 'dhal', name: 'Dhal', culture: C, kind: 'shield', slot: 'shield', tier: 1, cost: 3,
    block: 0.19, weight: 3,
    note: 'Round shield of thick hide or steel with four bosses holding the grips.',
  },

  // ── Armor ───────────────────────────────────────────────
  {
    id: 'chilta', name: 'Chilta hazar masha', culture: C, kind: 'armor', slot: 'torso', tier: 1, cost: 3,
    material: 'padded', coverage: 0.88, weight: 4,
    note: '“Coat of a thousand nails”: padded fabric studded with rivets, sometimes with plates sewn inside.',
  },
  {
    id: 'zirah-bagtar', name: 'Zirah bagtar', culture: C, kind: 'armor', slot: 'torso', tier: 2, cost: 3,
    material: 'mail', coverage: 0.86, weight: 9,
    fitted: 0.25,
    note: 'Mail coat set with small plates. Often worn with four large plates, the char-aina, on top.',
  },
  {
    id: 'top', name: 'Top', culture: C, kind: 'armor', slot: 'head', tier: 1, cost: 3,
    material: 'plate', coverage: 0.72, weight: 2,
    note: 'Steel helmet with a sliding nasal bar and a mail curtain over the neck.',
  },
  {
    id: 'bazu-band', name: 'Bazu band', culture: C, kind: 'armor', slot: 'arms', tier: 2, cost: 3,
    material: 'plate', coverage: 0.65, weight: 1.5,
    note: 'Steel forearm guard, often with a mail glove.',
  },

  // ── Training ────────────────────────────────────────────
  {
    id: 'kushti', name: 'Kushti', culture: C, kind: 'perk', slot: 'perk', tier: 1, cost: 3,
    mods: { grapple: 0.12, takedown: 0.2 }, effect: 'Clinch: +12% accuracy, +20% throw chance; better at holding or escaping it.',
    note: 'Wrestling in the akhara, an old tradition across north India.',
  },
  {
    id: 'shikar', name: 'Shikar', culture: C, kind: 'perk', slot: 'perk', tier: 2, cost: 4,
    mods: { rangedAccuracy: 0.06, accuracy: 0.03 }, effect: '+6% ranged accuracy, +3% accuracy.',
    note: 'Hunting, including on horseback, was training as much as sport for the warrior nobility.',
  },
  {
    id: 'kshatriya-dharma', name: 'Clan honor', culture: C, kind: 'perk', slot: 'perk', tier: 3, cost: 5,
    mods: { power: 0.1, staminaMax: 10 }, effect: '+10% damage, +10 max stamina.',
    note: 'Rajput identity rested on clan, lineage and a warrior code celebrated by bards.',
  },
];
