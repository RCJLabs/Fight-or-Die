/**
 * Apache item pool, c. 1700–1886. Field meanings are documented in samurai.js.
 *
 * Apache warfare was mostly raiding and ambush in desert mountains, by
 * small groups famed for endurance and fieldcraft. Repeating rifles came
 * late, by trade and capture.
 */
const C = 'apache';

export const APACHE_ITEMS = [
  // ── Ranged ──────────────────────────────────────────────
  {
    id: 'apache-bow', name: 'Mulberry bow', culture: C, kind: 'weapon', slot: 'ranged', tier: 1, cost: 3,
    hands: 2, weight: 1, bands: { far: 1, reach: 0.5 },
    attacks: [{ type: 'thrust', power: 21 }], accuracy: 0.56, speed: 7, stamina: 5, ammo: 10, reload: 0,
    note: 'Self bow of mulberry or oak, often sinew-backed, with cane arrows.',
  },
  {
    id: 'apache-rifle', name: 'Repeating rifle', culture: C, kind: 'weapon', slot: 'ranged', tier: 3, cost: 8,
    hands: 2, weight: 4, bands: { far: 1, reach: 0.7 },
    attacks: [{ type: 'thrust', power: 38 }], accuracy: 0.54, speed: 4, stamina: 3,
    ammo: 8, reload: 1, penetration: 0.4,
    knockdown: 0.8,
    note: 'By the 1870s some Apache carried repeaters taken in raids or traded. The newest gun in the game.',
  },

  // ── Polearm ─────────────────────────────────────────────
  {
    id: 'apache-lance', name: 'Lance', culture: C, kind: 'weapon', slot: 'long', tier: 1, cost: 3,
    hands: 1, weight: 2.2, bands: { reach: 1, close: 0.4 },
    attacks: [{ type: 'thrust', power: 21 }], accuracy: 0.7, speed: 8, stamina: 6,
    note: 'Long lance, sometimes tipped with a blade from a Spanish or Mexican sword. Wielded in one hand, with a hide shield on the other arm.',
  },

  // ── Main weapons ────────────────────────────────────────
  {
    id: 'apache-club', name: 'War club', culture: C, kind: 'weapon', slot: 'main', tier: 1, cost: 3,
    hands: 1, weight: 1, bands: { reach: 0.1, close: 1, grapple: 0.4 },
    attacks: [{ type: 'blunt', power: 23 }], accuracy: 0.75, speed: 9, stamina: 5,
    note: 'Round stone sewn into rawhide on a flexible handle, so it whips.',
  },
  {
    id: 'captured-saber', name: 'Captured saber', culture: C, kind: 'weapon', slot: 'main', tier: 2, cost: 3,
    hands: 1, weight: 1.2, bands: { reach: 0.25, close: 1, grapple: 0.3 },
    attacks: [{ type: 'cut', power: 29 }, { type: 'thrust', power: 18 }], accuracy: 0.78, speed: 9, stamina: 6,
    bleed: 4,
    note: 'Spanish and Mexican swords taken in raids. Some were reused as lance heads.',
  },

  // ── Dagger ──────────────────────────────────────────────
  {
    id: 'apache-knife', name: 'Knife', culture: C, kind: 'weapon', slot: 'dagger', tier: 1, cost: 2,
    hands: 1, weight: 0.3, bands: { close: 0.3, grapple: 1 },
    attacks: [{ type: 'thrust', power: 17 }, { type: 'cut', power: 13 }], accuracy: 0.81, speed: 9, stamina: 4,
    gapFinding: 0.12,
    note: 'Belt knife, often worn in the top of the high moccasin.',
  },

  // ── Shield ──────────────────────────────────────────────
  {
    id: 'apache-shield', name: 'Hide shield', culture: C, kind: 'shield', slot: 'shield', tier: 1, cost: 2,
    block: 0.13, weight: 2,
    note: 'Round rawhide shield, painted with protective designs.',
  },

  // ── Armor ───────────────────────────────────────────────
  {
    id: 'apache-shirt', name: 'Cotton shirt', culture: C, kind: 'armor', slot: 'torso', tier: 1, cost: 1,
    material: 'padded', coverage: 0.65, weight: 1,
    note: 'Loose trade-cloth shirt. Not armor at all; the game lets it soften a blow.',
  },

  // ── Training ────────────────────────────────────────────
  {
    id: 'dikohe', name: 'Novice raids', culture: C, kind: 'perk', slot: 'perk', tier: 1, cost: 3,
    mods: { staminaMax: 10, accuracy: 0.03 }, effect: '+10 max stamina, +3% accuracy.',
    note: 'A youth served four raids as a novice, doing camp work under strict rules, before counting as a warrior.',
  },
  {
    id: 'ambush', name: 'Ambush', culture: C, kind: 'perk', slot: 'perk', tier: 2, cost: 4,
    mods: { firstStrike: 1 },
    effect: 'First main-weapon attack at sword range: strikes first, +20% accuracy, +30% power.',
    note: 'Apache fighters were famous for vanishing into open ground and striking without warning.',
  },
  {
    id: 'apache-war-leader', name: 'War leader', culture: C, kind: 'perk', slot: 'perk', tier: 3, cost: 5,
    mods: { power: 0.07, mobility: 0.05, defense: 0.02 }, effect: '+7% damage, better footwork (+2% dodge), +2% defense.',
    note: 'Leaders such as Cochise, Victorio and Geronimo held out for years against two armies.',
  },
];
