/**
 * Gladiator item pool, c. 100 BC–AD 300. Field meanings are documented in samurai.js.
 * `entangles`: on a hit, the chance the target is tangled and loses their next action.
 *
 * Gladiators fought as set types with set kit. The pool mixes the murmillo
 * (big shield, sword, crested helmet) and the retiarius (net, trident,
 * dagger, no helmet). Real bouts paired types; a build that mixes them is
 * the game's liberty.
 */
const C = 'gladiator';

export const GLADIATOR_ITEMS = [
  // ── Ranged ──────────────────────────────────────────────
  {
    id: 'rete', name: 'Rete', culture: C, kind: 'weapon', slot: 'ranged', tier: 1, cost: 3,
    hands: 1, weight: 2, bands: { far: 0.3, reach: 1, close: 0.6 },
    attacks: [{ type: 'blunt', power: 5 }], accuracy: 0.6, speed: 7, stamina: 5, ammo: 2, reload: 0,
    entangles: 0.6,
    note: 'The retiarius’s weighted net. Thrown to tangle an opponent; a miss left him to fight on with the trident.',
  },

  // ── Polearm ─────────────────────────────────────────────
  {
    id: 'fuscina', name: 'Fuscina', culture: C, kind: 'weapon', slot: 'long', tier: 1, cost: 3,
    hands: 2, weight: 2.5, bands: { reach: 1, close: 0.6 },
    attacks: [{ type: 'thrust', power: 21 }], accuracy: 0.73, speed: 8, stamina: 6, gapFinding: 0.1,
    note: 'Trident, a fishing spear. Its three points made shallow, matched wounds, still visible on skeletons from a gladiator cemetery at Ephesus.',
  },

  // ── Main weapons ────────────────────────────────────────
  {
    id: 'glad-gladius', name: 'Gladius', culture: C, kind: 'weapon', slot: 'main', tier: 1, cost: 4,
    hands: 1, weight: 0.9, bands: { reach: 0.1, close: 1, grapple: 0.4 },
    attacks: [{ type: 'thrust', power: 24 }, { type: 'cut', power: 17 }], accuracy: 0.77, speed: 8, stamina: 6,
    gapFinding: 0.1,
    note: 'The short sword that gave gladiators their name.',
  },
  {
    id: 'sica', name: 'Sica', culture: C, kind: 'weapon', slot: 'main', tier: 3, cost: 4,
    hands: 1, weight: 0.8, bands: { reach: 0.1, close: 1, grapple: 0.4 },
    attacks: [{ type: 'cut', power: 22 }, { type: 'thrust', power: 20 }], accuracy: 0.78, speed: 9, stamina: 5,
    gapFinding: 0.12,
    bleed: 5,
    note: 'Curved short sword of the thraex, meant to hook around a shield’s edge. The game makes its cuts bleed.',
  },

  // ── Dagger ──────────────────────────────────────────────
  {
    id: 'glad-pugio', name: 'Pugio', culture: C, kind: 'weapon', slot: 'dagger', tier: 1, cost: 2,
    hands: 1, weight: 0.4, bands: { close: 0.3, grapple: 1 },
    attacks: [{ type: 'thrust', power: 17 }, { type: 'cut', power: 11 }], accuracy: 0.8, speed: 9, stamina: 4,
    gapFinding: 0.15,
    note: 'The retiarius’s last weapon once net and trident were gone.',
  },

  // ── Shields ─────────────────────────────────────────────
  {
    id: 'glad-scutum', name: 'Murmillo shield', culture: C, kind: 'shield', slot: 'shield', tier: 1, cost: 3,
    block: 0.22, weight: 5,
    note: 'Tall curved rectangular shield like the legion’s.',
  },
  {
    id: 'parmula', name: 'Parmula', culture: C, kind: 'shield', slot: 'shield', tier: 1, cost: 2,
    block: 0.14, weight: 2,
    note: 'The thraex’s small square shield: less cover, much quicker.',
  },

  // ── Armor ───────────────────────────────────────────────
  {
    id: 'murmillo-helm', name: 'Murmillo helmet', culture: C, kind: 'armor', slot: 'head', tier: 1, cost: 4,
    material: 'bronze', coverage: 0.88, weight: 3.5,
    note: 'Broad-brimmed bronze helmet with a grille over the face and a tall crest. Heavy and hard to see out of.',
  },
  {
    id: 'glad-manica', name: 'Manica', culture: C, kind: 'armor', slot: 'arms', tier: 1, cost: 2,
    material: 'padded', coverage: 0.8, weight: 1,
    note: 'Arm guard of quilted linen, sometimes with metal scales, on the weapon arm.',
  },
  {
    id: 'galerus', name: 'Galerus', culture: C, kind: 'armor', slot: 'arms', tier: 2, cost: 3,
    material: 'bronze', coverage: 0.7, weight: 1.5,
    rank: 0.01,
    note: 'The retiarius’s tall metal shoulder guard, his only real armor.',
  },
  {
    id: 'glad-greaves', name: 'Greaves', culture: C, kind: 'armor', slot: 'legs', tier: 2, cost: 3,
    material: 'bronze', coverage: 0.6, weight: 1.5,
    note: 'Bronze greaves over padded wrappings. Gladiators fought bare-chested, so the torso slot stays empty.',
  },

  // ── Training ────────────────────────────────────────────
  {
    id: 'ludus', name: 'Ludus drill', culture: C, kind: 'perk', slot: 'perk', tier: 1, cost: 3,
    mods: { accuracy: 0.05 }, effect: '+5% accuracy.',
    note: 'Gladiator schools trained men against the palus, a wooden post, under a doctor of their type.',
  },
  {
    id: 'crowd-favorite', name: 'Crowd favorite', culture: C, kind: 'perk', slot: 'perk', tier: 2, cost: 4,
    mods: { power: 0.1 }, effect: '+10% damage.',
    note: 'Popular fighters were expensive assets. Graffiti at Pompeii celebrates their wins.',
  },
  {
    id: 'rudis', name: 'The rudis', culture: C, kind: 'perk', slot: 'perk', tier: 3, cost: 5,
    mods: { power: 0.08, staminaMax: 10 }, effect: '+8% damage, +10 max stamina.',
    note: 'A wooden sword given to a gladiator granted his freedom. Some went back to the arena anyway.',
  },
];
