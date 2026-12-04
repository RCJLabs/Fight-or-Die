/**
 * Spartan hoplite item pool, c. 650–371 BC (to the defeat at Leuctra).
 * Field meanings are documented in samurai.js.
 */
const C = 'spartan';

export const SPARTAN_ITEMS = [
  // ── Ranged ──────────────────────────────────────────────
  {
    id: 'akontia', name: 'Javelins', culture: C, kind: 'weapon', slot: 'ranged', tier: 2, cost: 3,
    hands: 1, weight: 1.5, bands: { far: 0.8, reach: 1 },
    attacks: [{ type: 'thrust', power: 28 }], accuracy: 0.62, speed: 6, stamina: 6, ammo: 3, reload: 0,
    penetration: 0.15,
    note: 'Light troops threw them. A heavily armed hoplite rarely did. Included for options.',
  },

  // ── Polearm ─────────────────────────────────────────────
  {
    id: 'dory', name: 'Dory', culture: C, kind: 'weapon', slot: 'long', tier: 1, cost: 3,
    hands: 1, weight: 2, bands: { reach: 1, close: 0.55 },
    attacks: [{ type: 'thrust', power: 20 }], accuracy: 0.72, speed: 8, stamina: 6, gapFinding: 0.05,
    note: 'Spear of roughly 2–3 m, used overhand over the shield. A bronze butt-spike (sauroter) served as a backup point.',
  },

  // ── Main weapons ────────────────────────────────────────
  {
    id: 'xiphos', name: 'Xiphos', culture: C, kind: 'weapon', slot: 'main', tier: 1, cost: 3,
    hands: 1, weight: 0.9, bands: { reach: 0.1, close: 1, grapple: 0.5 },
    attacks: [{ type: 'cut', power: 20 }, { type: 'thrust', power: 20 }], accuracy: 0.76, speed: 9, stamina: 6,
    note: 'Short leaf-bladed sidearm for when the spear broke.',
  },
  {
    id: 'kopis', name: 'Kopis', culture: C, kind: 'weapon', slot: 'main', tier: 2, cost: 4,
    hands: 1, weight: 1.1, bands: { reach: 0.15, close: 1, grapple: 0.3 },
    attacks: [{ type: 'cut', power: 29 }], accuracy: 0.75, speed: 8, stamina: 7,
    bleed: 2,
    note: 'Forward-curved chopping sword, weighted toward the tip.',
  },

  // ── Dagger ──────────────────────────────────────────────
  {
    id: 'encheiridion', name: 'Encheiridion', culture: C, kind: 'weapon', slot: 'dagger', tier: 1, cost: 2,
    hands: 1, weight: 0.3, bands: { close: 0.3, grapple: 1 },
    attacks: [{ type: 'thrust', power: 16 }, { type: 'cut', power: 10 }], accuracy: 0.8, speed: 9, stamina: 4,
    gapFinding: 0.15,
    note: 'Greek for “in the hand”: a dagger.',
  },

  // ── Shield ──────────────────────────────────────────────
  {
    id: 'aspis', name: 'Aspis', culture: C, kind: 'shield', slot: 'shield', tier: 1, cost: 4,
    block: 0.2, weight: 8,
    note: 'About 1 m across, wood faced with bronze, carried on the forearm. Plutarch attributes “with it or on it” to Spartan mothers.',
  },

  // ── Armor ───────────────────────────────────────────────
  {
    id: 'linothorax', name: 'Linothorax', culture: C, kind: 'armor', slot: 'torso', tier: 1, cost: 3,
    material: 'padded', coverage: 0.85, weight: 4,
    note: 'Laminated or quilted linen cuirass. How it was made is debated. Modern reconstructions stop a lot.',
  },
  {
    id: 'bronze-cuirass', name: 'Bronze cuirass', culture: C, kind: 'armor', slot: 'torso', tier: 3, cost: 6,
    material: 'bronze', coverage: 0.85, weight: 8,
    fitted: 0.5,
    note: 'Bell or muscle cuirass of hammered bronze. By the later period many hoplites had dropped it for lighter gear. Muscle cuirasses were shaped to the wearer.',
  },
  {
    id: 'corinthian-helm', name: 'Corinthian helmet', culture: C, kind: 'armor', slot: 'head', tier: 1, cost: 3,
    material: 'bronze', coverage: 0.85, weight: 2,
    note: 'Full-face bronze helmet. Excellent cover, poor hearing and peripheral vision.',
  },
  {
    id: 'knemides', name: 'Bronze greaves', culture: C, kind: 'armor', slot: 'legs', tier: 2, cost: 3,
    material: 'bronze', coverage: 0.65, weight: 2.5,
    note: 'Knemides: shin guards shaped to the leg. They held on by their own spring.',
  },
  {
    id: 'greek-arm-guard', name: 'Bronze arm guard', culture: C, kind: 'armor', slot: 'arms', tier: 2, cost: 3,
    material: 'bronze', coverage: 0.5, weight: 1.5,
    note: 'Bronze guards for the upper and lower arm are known from Archaic dedications at Olympia. By the Classical period hoplites had dropped them; the game keeps them in the Spartan’s pool.',
  },

  // ── Training ────────────────────────────────────────────
  {
    id: 'pale', name: 'Palē', culture: C, kind: 'perk', slot: 'perk', tier: 2, cost: 4,
    mods: { grapple: 0.12, takedown: 0.3 }, effect: 'Clinch: +12% accuracy, +30% throw chance; better at holding or escaping it.',
    note: 'Greek wrestling. Spartans trained in it, though Plutarch says they avoided competing in boxing and pankration.',
  },
  {
    id: 'phalanx-drill', name: 'Phalanx drill', culture: C, kind: 'perk', slot: 'perk', tier: 2, cost: 4,
    mods: { block: 0.04, accuracy: 0.02 }, effect: '+4% shield block, +2% accuracy.',
    note: 'Spartans were unusual in drilling as full-time soldiers while other Greek hoplites were citizen part-timers.',
  },
  {
    id: 'othismos', name: 'Othismos', culture: C, kind: 'perk', slot: 'perk', tier: 3, cost: 5,
    mods: { power: 0.04, mobility: 0.05 }, effect: '+4% damage, better footwork (+2% dodge).',
    note: 'The “push” of the phalanx. Whether it was a literal shoving match is one of the field’s long-running debates.',
  },
];
