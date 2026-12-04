/**
 * Roman legionary item pool, roughly the late Republic through the 2nd century AD.
 * Field meanings are documented in samurai.js.
 */
const C = 'roman';

export const ROMAN_ITEMS = [
  // ── Ranged ──────────────────────────────────────────────
  {
    id: 'pilum', name: 'Pilum', culture: C, kind: 'weapon', slot: 'ranged', tier: 1, cost: 4,
    hands: 1, weight: 2, bands: { far: 0.8, reach: 1 },
    attacks: [{ type: 'thrust', power: 30 }], accuracy: 0.58, speed: 6, stamina: 7, ammo: 2, reload: 0,
    penetration: 0.3, foulsShield: true,
    note: 'Heavy javelin thrown just before contact. A pilum stuck in a shield made it too awkward to use, so the target dropped it.',
  },

  // ── Polearms ────────────────────────────────────────────
  {
    id: 'hasta', name: 'Hasta', culture: C, kind: 'weapon', slot: 'long', tier: 2, cost: 3,
    hands: 1, weight: 2.2, bands: { reach: 1, close: 0.5 },
    attacks: [{ type: 'thrust', power: 20 }], accuracy: 0.72, speed: 8, stamina: 6, gapFinding: 0.05,
    note: 'Thrusting spear. It was the triarii’s weapon in the earlier Republic. Imperial legionaries mostly carried pila instead.',
  },

  // ── Main weapons ────────────────────────────────────────
  {
    id: 'gladius', name: 'Gladius', culture: C, kind: 'weapon', slot: 'main', tier: 1, cost: 4,
    hands: 1, weight: 1, bands: { reach: 0.15, close: 1, grapple: 0.5 },
    attacks: [{ type: 'thrust', power: 22 }, { type: 'cut', power: 17 }], accuracy: 0.76, speed: 9, stamina: 7,
    gapFinding: 0.1,
    note: 'Short sword for close work from behind the scutum. Often described as thrust-only, but it cut well too.',
  },
  {
    id: 'spatha', name: 'Spatha', culture: C, kind: 'weapon', slot: 'main', tier: 3, cost: 5,
    hands: 1, weight: 1.3, bands: { reach: 0.35, close: 1, grapple: 0.3 },
    attacks: [{ type: 'cut', power: 28 }, { type: 'thrust', power: 21 }], accuracy: 0.76, speed: 8, stamina: 7,
    gapFinding: 0.1,
    parry: 0.08,
    note: 'Longer sword, first used by cavalry and auxiliaries. It eventually replaced the gladius. Its length helps it parry.',
  },

  // ── Dagger ──────────────────────────────────────────────
  {
    id: 'pugio', name: 'Pugio', culture: C, kind: 'weapon', slot: 'dagger', tier: 1, cost: 2,
    hands: 1, weight: 0.4, bands: { close: 0.3, grapple: 1 },
    attacks: [{ type: 'thrust', power: 17 }], accuracy: 0.8, speed: 9, stamina: 4, gapFinding: 0.15,
    note: 'Broad-bladed military dagger.',
  },

  // ── Shield ──────────────────────────────────────────────
  {
    id: 'scutum', name: 'Scutum', culture: C, kind: 'shield', slot: 'shield', tier: 1, cost: 4,
    block: 0.18, weight: 7,
    note: 'Large curved shield of laminated wood, roughly 6–10 kg. Built for formation fighting, and heavy to carry alone.',
  },

  // ── Armor ───────────────────────────────────────────────
  {
    id: 'lorica-hamata', name: 'Lorica hamata', culture: C, kind: 'armor', slot: 'torso', tier: 1, cost: 4,
    material: 'mail', coverage: 0.85, weight: 9,
    note: 'Mail shirt with shoulder doubling. The most widely used Roman armor over the centuries.',
  },
  {
    id: 'lorica-segmentata', name: 'Lorica segmentata', culture: C, kind: 'armor', slot: 'torso', tier: 3, cost: 7,
    material: 'plate', coverage: 0.7, weight: 9,
    fitted: 0.5,
    note: 'Iron bands over the torso and shoulders, used c. 1st–3rd century. Iconic, but never universal. Unlike mail it left the hips and lower belly bare. Its weight hung from the shoulders and moved with the body.',
  },
  {
    id: 'galea', name: 'Galea', culture: C, kind: 'armor', slot: 'head', tier: 1, cost: 3,
    material: 'plate', coverage: 0.75, weight: 2,
    note: 'Iron helmet with large cheek guards and a neck flare. The face stays open.',
  },
  {
    id: 'manica', name: 'Manica', culture: C, kind: 'armor', slot: 'arms', tier: 1, cost: 3,
    material: 'plate', coverage: 0.45, weight: 1.5,
    note: 'Segmented arm guard for the sword arm only, hence the low coverage. Shown on the Adamclisi monument from the Dacian Wars.',
  },
  {
    id: 'ocrea', name: 'Ocrea', culture: C, kind: 'armor', slot: 'legs', tier: 2, cost: 2,
    material: 'bronze', coverage: 0.55, weight: 1.5,
    note: 'Greave for the leading leg. Worn by centurions, and by some legionaries in specific campaigns.',
  },

  // ── Training ────────────────────────────────────────────
  {
    id: 'palus-drill', name: 'Drill at the post', culture: C, kind: 'perk', slot: 'perk', tier: 1, cost: 3,
    mods: { block: 0.05, accuracy: 0.03 }, effect: '+5% shield block, +3% accuracy.',
    note: 'Vegetius describes recruits practicing against a wooden post with weighted wooden swords and wicker shields.',
  },
  {
    id: 'forced-march', name: 'Forced march', culture: C, kind: 'perk', slot: 'perk', tier: 2, cost: 4,
    mods: { staminaMax: 15, weightPenalty: -0.15 }, effect: '+15 max stamina; carried weight costs 15% less stamina and dodge.',
    note: 'Legionaries marched long distances carrying their kit, earning the nickname “Marius’ mules”.',
  },
  {
    id: 'veteran', name: 'Veteran of the legion', culture: C, kind: 'perk', slot: 'perk', tier: 3, cost: 5,
    mods: { staminaMax: 10, defense: 0.02 }, effect: '+10 max stamina, +2% defense.',
    note: 'Enlistment ran around 20–25 years. A veteran had seen everything.',
  },
];
