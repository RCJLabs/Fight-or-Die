/**
 * Varangian Guard item pool, c. 988–1204. Field meanings are documented in samurai.js.
 *
 * The Byzantine emperors' guard of foreigners: Norsemen and Rus' at first,
 * and after 1066 more and more Englishmen. Byzantine writers called them
 * axe-bearers. Their kit mixed northern weapons with Byzantine armor
 * bought on imperial pay.
 */
const C = 'varangian';

export const VARANGIAN_ITEMS = [
  // ── Ranged ──────────────────────────────────────────────
  {
    id: 'varangian-bow', name: 'Composite bow', culture: C, kind: 'weapon', slot: 'ranged', tier: 2, cost: 4,
    hands: 2, weight: 1.2, bands: { far: 1, reach: 0.4 },
    attacks: [{ type: 'thrust', power: 22 }], accuracy: 0.56, speed: 6, stamina: 6, ammo: 10, reload: 0,
    note: 'Byzantine military manuals wanted foot soldiers able to shoot. How much the Guard itself used the bow is not recorded; the game gives it the army’s bow.',
  },

  // ── Polearms ────────────────────────────────────────────
  {
    id: 'varangian-spear', name: 'Spear', culture: C, kind: 'weapon', slot: 'long', tier: 1, cost: 3,
    hands: 1, weight: 2, bands: { reach: 1, close: 0.5 },
    attacks: [{ type: 'thrust', power: 20 }, { type: 'cut', power: 13 }], accuracy: 0.72, speed: 8, stamina: 6,
    gapFinding: 0.05,
    note: 'Broad-bladed spear, used one-handed behind a shield in the northern way.',
  },
  {
    id: 'varangian-axe', name: 'Broad axe', culture: C, kind: 'weapon', slot: 'long', tier: 1, cost: 5,
    hands: 2, weight: 2.5, bands: { reach: 1, close: 0.9, grapple: 0.1 },
    attacks: [{ type: 'cut', power: 36 }], accuracy: 0.71, speed: 6, stamina: 9,
    note: 'The long two-handed axe was the Guard’s mark: Byzantine writers, Anna Komnene among them, call the guardsmen axe-bearers.',
  },

  // ── Main weapons ────────────────────────────────────────
  {
    id: 'spathion', name: 'Spathion', culture: C, kind: 'weapon', slot: 'main', tier: 1, cost: 3,
    hands: 1, weight: 1.2, bands: { reach: 0.25, close: 1, grapple: 0.3 },
    attacks: [{ type: 'cut', power: 25 }, { type: 'thrust', power: 16 }], accuracy: 0.76, speed: 8, stamina: 7,
    note: 'Straight double-edged sword, the Byzantine descendant of the Roman spatha.',
  },
  {
    id: 'paramerion', name: 'Paramērion', culture: C, kind: 'weapon', slot: 'main', tier: 2, cost: 4,
    hands: 1, weight: 1.2, bands: { reach: 0.25, close: 1, grapple: 0.3 },
    attacks: [{ type: 'cut', power: 28 }, { type: 'thrust', power: 12 }], accuracy: 0.77, speed: 8, stamina: 6,
    bleed: 2,
    note: 'Single-edged sword worn at the hip, named in 10th-century military manuals. Its exact shape is debated; the game draws it slightly curved.',
  },
  {
    id: 'siderorabdion', name: 'Iron mace', culture: C, kind: 'weapon', slot: 'main', tier: 2, cost: 4,
    hands: 1, weight: 1.5, bands: { reach: 0.1, close: 1, grapple: 0.4 },
    attacks: [{ type: 'blunt', power: 28 }], accuracy: 0.71, speed: 7, stamina: 8,
    knockdown: 0.18,
    note: 'All-iron mace, a siderorabdion. Tenth-century Byzantine manuals list it among the arms of heavy troops.',
  },

  // ── Dagger ──────────────────────────────────────────────
  {
    id: 'varangian-seax', name: 'Seax', culture: C, kind: 'weapon', slot: 'dagger', tier: 1, cost: 2,
    hands: 1, weight: 0.5, bands: { close: 0.5, grapple: 1 },
    attacks: [{ type: 'cut', power: 16 }, { type: 'thrust', power: 16 }], accuracy: 0.78, speed: 8, stamina: 5,
    gapFinding: 0.1,
    note: 'Single-edged knife of the north.',
  },

  // ── Shield ──────────────────────────────────────────────
  {
    id: 'kite-shield', name: 'Kite shield', culture: C, kind: 'shield', slot: 'shield', tier: 1, cost: 3,
    block: 0.17, weight: 4,
    note: 'Long almond-shaped shield, in use in Byzantium as in the west by the 11th century. It covers the leading leg better than a round one.',
  },

  // ── Armor ───────────────────────────────────────────────
  {
    id: 'kavadion', name: 'Padded coat', culture: C, kind: 'armor', slot: 'torso', tier: 1, cost: 2,
    material: 'padded', coverage: 0.85, weight: 3.5,
    note: 'Thick quilted coat, worn alone or under armor. Byzantine manuals call it a kabadion.',
  },
  {
    id: 'lorikion', name: 'Mail shirt', culture: C, kind: 'armor', slot: 'torso', tier: 1, cost: 4,
    material: 'mail', coverage: 0.87, weight: 9,
    note: 'Mail shirt, a lorikion to the Byzantines. Imperial pay put good armor within a guardsman’s reach.',
  },
  {
    id: 'klibanion', name: 'Klibanion', culture: C, kind: 'armor', slot: 'torso', tier: 3, cost: 6,
    material: 'lamellar', coverage: 0.88, weight: 9,
    fitted: 0.5,
    note: 'Sleeveless cuirass of iron lames laced together, the Byzantine heavy soldier’s armor. Laced lames move with the body.',
  },
  {
    id: 'varangian-helm', name: 'Conical helmet', culture: C, kind: 'armor', slot: 'head', tier: 1, cost: 3,
    material: 'plate', coverage: 0.72, weight: 2,
    note: 'Conical iron helmet with a nasal or a mail curtain, common across Europe and Byzantium in the 11th century.',
  },
  {
    id: 'varangian-arm-guards', name: 'Splinted arm guards', culture: C, kind: 'armor', slot: 'arms', tier: 2, cost: 3,
    material: 'lamellar', coverage: 0.62, weight: 1.5,
    note: 'Byzantine heavy troops wore splinted or lamellar arm defenses. Whether guardsmen did is not known; the game lets them.',
  },
  {
    id: 'varangian-greaves', name: 'Splinted greaves', culture: C, kind: 'armor', slot: 'legs', tier: 2, cost: 3,
    material: 'lamellar', coverage: 0.6, weight: 2,
    note: 'Leg guards of splints or scales. Byzantine heavy troops had them; whether guardsmen did is not known.',
  },

  // ── Training ────────────────────────────────────────────
  {
    id: 'guard-oath', name: 'Oath of service', culture: C, kind: 'perk', slot: 'perk', tier: 1, cost: 3,
    mods: { staminaMax: 10, defense: 0.03 }, effect: '+10 max stamina, +3% defense.',
    note: 'Guardsmen swore an oath to the emperor and were paid well for it. Byzantine writers praise their loyalty.',
  },
  {
    id: 'english-exiles', name: 'Exiles of 1066', culture: C, kind: 'perk', slot: 'perk', tier: 2, cost: 4,
    mods: { power: 0.08, staminaMax: 5 }, effect: '+8% damage, +5 max stamina.',
    note: 'After the Norman conquest of 1066 many English warriors made their way to Constantinople. By the 12th century the Guard was largely English.',
  },
  {
    id: 'on-the-walls', name: 'On the walls', culture: C, kind: 'perk', slot: 'perk', tier: 3, cost: 5,
    mods: { power: 0.1, defense: 0.04 }, effect: '+10% damage, +4% defense.',
    note: 'In 1203 the crusader Villehardouin saw English and Danes with axes holding the walls of Constantinople against the Fourth Crusade.',
  },
];
