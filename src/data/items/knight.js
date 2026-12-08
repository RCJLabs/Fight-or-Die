/**
 * Knight item pool, roughly 1350–1500: Western European foot combat in
 * mail transitioning to full plate. Field meanings are documented in
 * samurai.js.
 */
const C = 'knight';

export const KNIGHT_ITEMS = [
  // ── Ranged ──────────────────────────────────────────────
  {
    id: 'crossbow', name: 'Crossbow', culture: C, kind: 'weapon', slot: 'ranged', tier: 2, cost: 5,
    hands: 2, weight: 4.5, bands: { far: 1, reach: 0.5 },
    attacks: [{ type: 'thrust', power: 38 }], accuracy: 0.62, speed: 3, stamina: 4,
    ammo: 8, reload: 1, penetration: 0.3,
    note: 'Knights mostly left crossbows to hired troops. Included so the knight has a ranged option. Cut it if you want strict accuracy.',
  },

  // ── Polearms ────────────────────────────────────────────
  {
    id: 'spear', name: 'Spear', culture: C, kind: 'weapon', slot: 'long', tier: 1, cost: 3,
    hands: 1, weight: 2.5, bands: { reach: 1, close: 0.5 },
    attacks: [{ type: 'thrust', power: 20 }], accuracy: 0.72, speed: 8, stamina: 6, gapFinding: 0.05,
    note: 'Used one-handed, so it works with a shield. Men-at-arms who fought on foot often cut their lances down to spear length: Froissart has the French knights at Poitiers (1356) shorten theirs to five feet.',
  },
  {
    id: 'poleaxe', name: 'Poleaxe', culture: C, kind: 'weapon', slot: 'long', tier: 2, cost: 6,
    hands: 2, weight: 2.5, bands: { reach: 1, close: 0.8, grapple: 0.2 },
    attacks: [{ type: 'blunt', power: 27 }, { type: 'cut', power: 24 }, { type: 'thrust', power: 21 }],
    accuracy: 0.68, speed: 6, stamina: 10, gapFinding: 0.1,
    sunder: 0.18,
    grip: { name: 'shortened', bands: { close: 1, grapple: 0.8 }, attacks: [{ type: 'blunt', power: 25 }, { type: 'thrust', power: 21 }] },
    note: 'The 15th-century knight’s favorite foot-combat weapon: hammer, axe and spike on a roughly 1.8 m shaft. Fight manuals show it gripped short to fight up close, with the butt spike as well as the head.',
  },

  // ── Main weapons ────────────────────────────────────────
  {
    id: 'arming-sword', name: 'Arming sword', culture: C, kind: 'weapon', slot: 'main', tier: 1, cost: 3,
    hands: 1, weight: 1.1, bands: { reach: 0.2, close: 1, grapple: 0.3 },
    attacks: [{ type: 'cut', power: 22 }, { type: 'thrust', power: 18 }], accuracy: 0.75, speed: 8, stamina: 6,
    note: 'One-handed sword, usually paired with a shield.',
  },
  {
    id: 'mace', name: 'Flanged mace', culture: C, kind: 'weapon', slot: 'main', tier: 2, cost: 4,
    hands: 1, weight: 1.5, bands: { reach: 0.1, close: 1, grapple: 0.4 },
    attacks: [{ type: 'blunt', power: 27 }], accuracy: 0.7, speed: 7, stamina: 8,
    sunder: 0.12,
    note: 'The flanges concentrate force to dent plate and drive trauma through it.',
  },
  {
    id: 'longsword', name: 'Longsword', culture: C, kind: 'weapon', slot: 'main', tier: 2, cost: 5,
    hands: 2, weight: 1.5, bands: { reach: 0.45, close: 1, grapple: 0.5 },
    attacks: [{ type: 'cut', power: 26 }, { type: 'thrust', power: 23 }], accuracy: 0.74, speed: 7, stamina: 8,
    gapFinding: 0.1,
    parry: 0.05,
    grip: { name: 'half-sword', bands: { close: 0.8, grapple: 1 }, attacks: [{ type: 'thrust', power: 26 }], accuracy: 0.04, gapFinding: 0.35 },
    note: 'Two-handed sword. Against plate, fighters gripped the blade with one hand (“half-swording”) to steer the point.',
  },
  {
    id: 'estoc', name: 'Estoc', culture: C, kind: 'weapon', slot: 'main', tier: 3, cost: 5,
    hands: 2, weight: 1.6, bands: { reach: 0.5, close: 1, grapple: 0.5 },
    attacks: [{ type: 'thrust', power: 28 }], accuracy: 0.72, speed: 7, stamina: 7,
    gapFinding: 0.3, penetration: 0.1,
    firstBlow: true,
    note: 'Stiff thrusting sword with little or no edge, built for armor gaps. The game lets its long thrust land first.',
  },

  // ── Daggers ─────────────────────────────────────────────
  {
    id: 'bollock-dagger', name: 'Bollock dagger', culture: C, kind: 'weapon', slot: 'dagger', tier: 1, cost: 2,
    hands: 1, weight: 0.3, bands: { close: 0.3, grapple: 1 },
    attacks: [{ type: 'thrust', power: 16 }, { type: 'cut', power: 8 }], accuracy: 0.8, speed: 9, stamina: 4,
    gapFinding: 0.15,
    note: 'Common everyday dagger, named for its two-lobed guard.',
  },
  {
    id: 'rondel-dagger', name: 'Rondel dagger', culture: C, kind: 'weapon', slot: 'dagger', tier: 2, cost: 4,
    hands: 1, weight: 0.4, bands: { close: 0.3, grapple: 1 },
    attacks: [{ type: 'thrust', power: 20 }], accuracy: 0.78, speed: 8, stamina: 5,
    gapFinding: 0.25, penetration: 0.2,
    sunder: 0.12,
    note: 'The standard 15th-century dagger for killing a man in armor: visor slits, armpits, groin.',
  },

  // ── Shield ──────────────────────────────────────────────
  {
    id: 'heater-shield', name: 'Heater shield', culture: C, kind: 'shield', slot: 'shield', tier: 1, cost: 3,
    block: 0.15, weight: 3.5,
    note: 'Common through the 13th–14th c. Largely dropped on foot once full plate arrived, so pairing it with a plate cuirass is anachronistic.',
  },

  // ── Armor ───────────────────────────────────────────────
  {
    id: 'mail-hauberk', name: 'Mail hauberk', culture: C, kind: 'armor', slot: 'torso', tier: 1, cost: 4,
    material: 'mail', coverage: 0.9, weight: 9,
    note: 'Riveted mail shirt over a padded gambeson. Stops cuts well but does little against blunt force.',
  },
  {
    id: 'plate-cuirass', name: 'Plate cuirass', culture: C, kind: 'armor', slot: 'torso', tier: 3, cost: 8,
    material: 'plate', coverage: 0.9, weight: 12,
    proof: true,
    note: 'Breastplate and backplate over mail. Close to immune to cuts. The danger is thrusts into gaps and blunt trauma. From the 1500s the best breastplates were proofed: shot at, with the dent kept as proof.',
  },
  {
    id: 'mail-coif', name: 'Mail coif', culture: C, kind: 'armor', slot: 'head', tier: 1, cost: 2,
    material: 'mail', coverage: 0.8, weight: 2,
    note: 'Mail hood, often worn under a helmet.',
  },
  {
    id: 'bascinet', name: 'Visored bascinet', culture: C, kind: 'armor', slot: 'head', tier: 2, cost: 4,
    material: 'plate', coverage: 0.9, weight: 3,
    steady: true,
    note: 'Pointed helmet with a hinged visor. Vision and breathing suffer when it’s closed.',
  },
  {
    id: 'vambraces', name: 'Vambraces & gauntlets', culture: C, kind: 'armor', slot: 'arms', tier: 1, cost: 3,
    material: 'plate', coverage: 0.8, weight: 2.5,
    note: 'Plate arm defenses and articulated gauntlets.',
  },
  {
    id: 'greaves', name: 'Greaves & cuisses', culture: C, kind: 'armor', slot: 'legs', tier: 2, cost: 3,
    material: 'plate', coverage: 0.8, weight: 4,
    note: 'Plate for the shins and thighs.',
  },

  // ── Training ────────────────────────────────────────────
  {
    id: 'conditioning', name: 'Raised in armor', culture: C, kind: 'perk', slot: 'perk', tier: 1, cost: 3,
    mods: { weightPenalty: -0.25, staminaMax: 15 }, effect: 'Carried weight costs 25% less stamina and dodge; +15 max stamina.',
    note: 'A full harness weighed roughly 15–25 kg, spread over the whole body. Trained wearers could run, climb and get up off the ground.',
  },
  {
    id: 'half-swording', name: 'Half-swording', culture: C, kind: 'perk', slot: 'perk', tier: 2, cost: 4,
    mods: { gapFinding: 0.15 }, effect: '+15% chance for thrusts to find armor gaps.',
    note: 'Gripping the blade mid-length to steer the point into gaps. A staple of 15th-century German fight books.',
  },
  {
    id: 'ringen', name: 'Armored wrestling', culture: C, kind: 'perk', slot: 'perk', tier: 2, cost: 4,
    mods: { grapple: 0.12, takedown: 0.3 }, effect: 'Clinch: +12% accuracy, +30% throw chance; better at holding or escaping it.',
    note: 'Ringen im Harnisch: throws and locks to set up the dagger, from the same fight books.',
  },
  {
    id: 'destrier', name: 'Destrier', culture: C, kind: 'perk', slot: 'perk', tier: 3, cost: 6, mount: 'destrier',
    effect: 'Opens mounted; charges on the first tick, barded: braced polearms stop it less. The charge lands surer and harder and can knock them down.',
    note: 'The great warhorse, trained to charge into a line and often barded; worth many times a riding horse.',
  },
];
