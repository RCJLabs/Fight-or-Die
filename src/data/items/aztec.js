/**
 * Mexica (Aztec) jaguar warrior item pool, c. 1428–1521.
 * Field meanings are documented in samurai.js. `brittle`: an obsidian edge
 * loses that fraction of its damage each time it strikes metal armor (min 50%).
 *
 * Mexica warfare put heavy weight on taking captives alive; rank, including
 * entry to the jaguar and eagle orders, was earned by capturing enemies. The
 * kit and the passive lean into that rather than into later stereotypes.
 */
const C = 'aztec';

export const AZTEC_ITEMS = [
  // ── Ranged ──────────────────────────────────────────────
  {
    id: 'atlatl', name: 'Atlatl & darts', culture: C, kind: 'weapon', slot: 'ranged', tier: 1, cost: 3,
    hands: 1, weight: 1.5, bands: { far: 1, reach: 0.6 },
    attacks: [{ type: 'thrust', power: 25 }], accuracy: 0.52, speed: 6, stamina: 6, ammo: 5, reload: 0,
    note: 'Spear-thrower that throws a long dart far harder than a hand throw.',
  },
  {
    id: 'tlahuitolli', name: 'Tlahuītōlli', culture: C, kind: 'weapon', slot: 'ranged', tier: 2, cost: 3,
    hands: 2, weight: 1.2, bands: { far: 1, reach: 0.4 },
    attacks: [{ type: 'thrust', power: 20 }], accuracy: 0.55, speed: 6, stamina: 6, ammo: 10, reload: 0,
    bleed: 1,
    note: 'Self bow, used mostly by archer units that opened the battle.',
  },

  // ── Polearm ─────────────────────────────────────────────
  {
    id: 'tepoztopilli', name: 'Tepoztopilli', culture: C, kind: 'weapon', slot: 'long', tier: 1, cost: 3,
    hands: 2, weight: 2, bands: { reach: 1, close: 0.6 },
    attacks: [{ type: 'cut', power: 24 }, { type: 'thrust', power: 18 }], accuracy: 0.7, speed: 7, stamina: 7,
    brittle: 0.08,
    note: 'Thrusting spear with a broad head edged in obsidian blades.',
  },

  // ── Main weapons ────────────────────────────────────────
  {
    id: 'macuahuitl', name: 'Macuahuitl', culture: C, kind: 'weapon', slot: 'main', tier: 1, cost: 4,
    hands: 1, weight: 1.5, bands: { reach: 0.2, close: 1, grapple: 0.3 },
    attacks: [{ type: 'cut', power: 29 }, { type: 'blunt', power: 14 }], accuracy: 0.72, speed: 7, stamina: 8,
    brittle: 0.1,
    note: 'Wooden club edged with obsidian blades, sharper than steel. Devastating on cloth, chips on metal. One-handed version.',
  },
  {
    id: 'quauhololli', name: 'Quauhololli', culture: C, kind: 'weapon', slot: 'main', tier: 2, cost: 4,
    hands: 1, weight: 1.6, bands: { reach: 0.1, close: 1, grapple: 0.4 },
    attacks: [{ type: 'blunt', power: 28 }], accuracy: 0.74, speed: 8, stamina: 7,
    knockdown: 0.18,
    note: 'Club with a heavy wooden ball head. Stunning blows suited the goal of taking captives.',
  },
  {
    id: 'great-macuahuitl', name: 'Two-handed macuahuitl', culture: C, kind: 'weapon', slot: 'main', tier: 3, cost: 6,
    hands: 2, weight: 2.5, bands: { reach: 0.5, close: 1, grapple: 0.2 },
    attacks: [{ type: 'cut', power: 47 }, { type: 'blunt', power: 24 }], accuracy: 0.76, speed: 6, stamina: 8,
    brittle: 0.1,
    bleed: 5,
    note: 'Large two-handed version. Spanish accounts describe it cutting deep. Most of those accounts concern unarmored targets or horses.',
  },

  // ── Dagger ──────────────────────────────────────────────
  {
    id: 'tecpatl', name: 'Tecpatl knife', culture: C, kind: 'weapon', slot: 'dagger', tier: 1, cost: 2,
    hands: 1, weight: 0.3, bands: { close: 0.3, grapple: 1 },
    attacks: [{ type: 'thrust', power: 16 }, { type: 'cut', power: 14 }], accuracy: 0.8, speed: 9, stamina: 4,
    gapFinding: 0.15, brittle: 0.1,
    note: 'Flint or obsidian knife.',
  },

  // ── Shield ──────────────────────────────────────────────
  {
    id: 'chimalli', name: 'Chimalli', culture: C, kind: 'shield', slot: 'shield', tier: 1, cost: 3,
    block: 0.17, weight: 2.5,
    note: 'Round shield of woven cane or wood, decorated with featherwork for higher ranks. Light.',
  },

  // ── Armor ───────────────────────────────────────────────
  {
    id: 'ichcahuipilli', name: 'Ichcahuipilli', culture: C, kind: 'armor', slot: 'torso', tier: 1, cost: 3,
    material: 'padded', coverage: 0.88, weight: 3,
    note: 'Thick quilted cotton armor. Spanish soldiers adopted it, finding it lighter and cooler than their own and good against darts and arrows.',
  },
  {
    id: 'jaguar-tlahuiztli', name: 'Jaguar tlahuiztli', culture: C, kind: 'armor', slot: 'torso', tier: 3, cost: 6,
    material: 'padded', coverage: 0.96, weight: 4.5,
    rank: 0.03,
    note: 'Full-body warrior suit worn over cotton armor, a jaguar skin or a jaguar-patterned imitation. A mark of rank earned by taking captives. The game says the rank it showed made its wearer harder to hit.',
  },
  {
    id: 'jaguar-helm', name: 'Jaguar helmet', culture: C, kind: 'armor', slot: 'head', tier: 2, cost: 3,
    material: 'padded', coverage: 0.75, weight: 1.5,
    note: 'Carved wooden helmet worn as an open jaguar head, the face looking out from the jaws.',
  },
  {
    id: 'matemecatl', name: 'Matemecatl', culture: C, kind: 'armor', slot: 'arms', tier: 1, cost: 2,
    material: 'padded', coverage: 0.45, weight: 0.5,
    note: 'Leather arm bands worn by warriors of rank. How much they protected is unclear, so the game gives them little coverage.',
  },
  {
    id: 'cotzehuatl', name: 'Cotzehuatl', culture: C, kind: 'armor', slot: 'legs', tier: 2, cost: 3,
    material: 'padded', coverage: 0.6, weight: 1,
    note: 'Greaves of wood or bark covered with leather, some sheathed in gold, worn by nobles. The game counts them as padded.',
  },

  // ── Training ────────────────────────────────────────────
  {
    id: 'calmecac', name: 'Calmecac schooling', culture: C, kind: 'perk', slot: 'perk', tier: 1, cost: 3,
    mods: { accuracy: 0.04, staminaMax: 10 }, effect: '+4% accuracy, +10 max stamina.',
    note: 'School for noble sons, including military training. Commoners trained in the telpochcalli.',
  },
  {
    id: 'seizing-captives', name: 'Seizing captives', culture: C, kind: 'perk', slot: 'perk', tier: 2, cost: 4,
    mods: { grapple: 0.12, takedown: 0.4 }, effect: 'Clinch: +12% accuracy, +40% throw chance; better at holding or escaping it.',
    note: 'Bringing an enemy down alive was the measure of a warrior. A fourth captive could earn entry to the jaguar or eagle orders.',
  },
  {
    id: 'flower-war-veteran', name: 'Flower-war veteran', culture: C, kind: 'perk', slot: 'perk', tier: 3, cost: 5,
    mods: { defense: 0.07, power: 0.08 }, effect: '+7% defense, +8% damage.',
    note: 'Xōchiyāōyōtl: ritualized wars with rival states. Their purpose (captives, training, politics) is debated.',
  },
];
