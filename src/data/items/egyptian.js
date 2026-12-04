/**
 * New Kingdom Egyptian item pool, c. 1550–1070 BC. Field meanings are documented in samurai.js.
 *
 * Bronze Age: weapons are bronze, and iron is a rare wonder. Most infantry
 * wore little armor; scale coats belonged to chariot crews.
 */
const C = 'egyptian';

export const EGYPTIAN_ITEMS = [
  // ── Ranged ──────────────────────────────────────────────
  {
    id: 'egypt-self-bow', name: 'Self bow', culture: C, kind: 'weapon', slot: 'ranged', tier: 1, cost: 3,
    hands: 2, weight: 1, bands: { far: 1, reach: 0.4 },
    attacks: [{ type: 'thrust', power: 20 }], accuracy: 0.55, speed: 6, stamina: 6, ammo: 10, reload: 0,
    note: 'Simple wooden bow, the Egyptian infantry bow for centuries.',
  },
  {
    id: 'egypt-composite-bow', name: 'Composite bow', culture: C, kind: 'weapon', slot: 'ranged', tier: 2, cost: 5,
    hands: 2, weight: 1.2, bands: { far: 1, reach: 0.5 },
    attacks: [{ type: 'thrust', power: 25 }], accuracy: 0.57, speed: 6, stamina: 6, ammo: 10, reload: 0,
    bleed: 0.5,
    note: 'Arrived with the chariot from western Asia. Tutankhamun’s tomb held dozens of bows.',
  },

  // ── Polearm ─────────────────────────────────────────────
  {
    id: 'egypt-spear', name: 'Spear', culture: C, kind: 'weapon', slot: 'long', tier: 1, cost: 3,
    hands: 1, weight: 2, bands: { reach: 1, close: 0.5 },
    attacks: [{ type: 'thrust', power: 20 }], accuracy: 0.71, speed: 8, stamina: 6,
    note: 'Bronze-headed spear, carried by infantry with a shield.',
  },

  // ── Main weapons ────────────────────────────────────────
  {
    id: 'khopesh', name: 'Khopesh', culture: C, kind: 'weapon', slot: 'main', tier: 1, cost: 4,
    hands: 1, weight: 1.5, bands: { reach: 0.2, close: 1, grapple: 0.3 },
    attacks: [{ type: 'cut', power: 26 }, { type: 'blunt', power: 10 }], accuracy: 0.74, speed: 7, stamina: 7,
    note: 'Bronze sickle-sword, cutting on the outside of the curve. Its hook could pull a shield aside.',
  },
  {
    id: 'egypt-axe', name: 'Piercing axe', culture: C, kind: 'weapon', slot: 'main', tier: 2, cost: 4,
    hands: 1, weight: 1.3, bands: { reach: 0.2, close: 1, grapple: 0.3 },
    attacks: [{ type: 'cut', power: 26 }], accuracy: 0.73, speed: 7, stamina: 7, penetration: 0.15,
    sunder: 0.25,
    note: 'Narrow-bladed axe socketed onto the haft, made to bite through hide armor and shields.',
  },
  {
    id: 'royal-khopesh', name: 'Royal khopesh', culture: C, kind: 'weapon', slot: 'main', tier: 3, cost: 6,
    hands: 1, weight: 1.6, bands: { reach: 0.25, close: 1, grapple: 0.3 },
    attacks: [{ type: 'cut', power: 30 }, { type: 'blunt', power: 12 }], accuracy: 0.76, speed: 7, stamina: 7,
    parry: 0.12,
    note: 'Finely cast examples survive from royal burials. Better bronze, same weapon. The game lets its hook catch a blade.',
  },

  // ── Daggers ─────────────────────────────────────────────
  {
    id: 'egypt-dagger', name: 'Bronze dagger', culture: C, kind: 'weapon', slot: 'dagger', tier: 1, cost: 2,
    hands: 1, weight: 0.4, bands: { close: 0.3, grapple: 1 },
    attacks: [{ type: 'thrust', power: 15 }, { type: 'cut', power: 12 }], accuracy: 0.79, speed: 9, stamina: 4,
    gapFinding: 0.1,
    note: 'Leaf-shaped bronze dagger.',
  },
  {
    id: 'meteoric-dagger', name: 'Meteoric iron dagger', culture: C, kind: 'weapon', slot: 'dagger', tier: 3, cost: 5,
    hands: 1, weight: 0.4, bands: { close: 0.3, grapple: 1 },
    attacks: [{ type: 'thrust', power: 20 }, { type: 'cut', power: 14 }], accuracy: 0.8, speed: 9, stamina: 4,
    gapFinding: 0.2, penetration: 0.2,
    sunder: 0.4,
    note: 'Tutankhamun was buried with a dagger forged from meteoric iron. Iron was rarer than gold; giving one to a soldier is a liberty. Iron against bronze: the game lets it split armor.',
  },

  // ── Shield ──────────────────────────────────────────────
  {
    id: 'egypt-shield', name: 'Hide shield', culture: C, kind: 'shield', slot: 'shield', tier: 1, cost: 3,
    block: 0.19, weight: 3,
    note: 'Wooden frame covered in cowhide, flat-bottomed with a rounded top.',
  },

  // ── Armor ───────────────────────────────────────────────
  {
    id: 'egypt-linen', name: 'Linen corselet', culture: C, kind: 'armor', slot: 'torso', tier: 1, cost: 2,
    material: 'padded', coverage: 0.8, weight: 2.5,
    note: 'Layers of linen or a quilted tunic. Many infantry fought in a kilt and nothing more.',
  },
  {
    id: 'egypt-scale', name: 'Bronze scale coat', culture: C, kind: 'armor', slot: 'torso', tier: 2, cost: 5,
    material: 'bronze', coverage: 0.85, weight: 8,
    rank: 0.01,
    note: 'Bronze scales sewn on leather or linen, worn mostly by chariot crews who had no hand free for a shield.',
  },
  {
    id: 'egypt-helm', name: 'Padded war cap', culture: C, kind: 'armor', slot: 'head', tier: 1, cost: 2,
    material: 'padded', coverage: 0.65, weight: 0.8,
    note: 'Thick cloth or leather headgear. Metal helmets were rare in Egypt.',
  },

  // ── Training ────────────────────────────────────────────
  {
    id: 'egypt-archery', name: 'Archery drill', culture: C, kind: 'perk', slot: 'perk', tier: 1, cost: 3,
    mods: { rangedAccuracy: 0.1 }, effect: '+10% ranged accuracy.',
    note: 'Pharaohs boasted of their archery. Amenhotep II claimed to shoot through copper targets.',
  },
  {
    id: 'medjay', name: 'Medjay scout', culture: C, kind: 'perk', slot: 'perk', tier: 2, cost: 4,
    mods: { mobility: 0.05, accuracy: 0.04, defense: 0.02 }, effect: 'Better footwork (+2% dodge), +4% accuracy, +2% defense.',
    note: 'The Medjay, originally Nubian desert people, served as scouts and later as an elite police force.',
  },
  {
    id: 'kadesh-veteran', name: 'Kadesh veteran', culture: C, kind: 'perk', slot: 'perk', tier: 3, cost: 5,
    mods: { power: 0.1, staminaMax: 10 }, effect: '+10% damage, +10 max stamina.',
    note: 'Kadesh, about 1274 BC, against the Hittites: one of the largest chariot battles ever fought.',
  },
];
