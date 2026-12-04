/**
 * Viking item pool, c. 793–1066. Field meanings are documented in samurai.js.
 * Evidence for Viking-age armor other than mail and helmets is thin; notes say so.
 */
const C = 'viking';

export const VIKING_ITEMS = [
  // ── Ranged ──────────────────────────────────────────────
  {
    id: 'viking-javelins', name: 'Throwing spears', culture: C, kind: 'weapon', slot: 'ranged', tier: 1, cost: 3,
    hands: 1, weight: 2, bands: { far: 0.8, reach: 1 },
    attacks: [{ type: 'thrust', power: 26 }], accuracy: 0.58, speed: 6, stamina: 6, ammo: 3, reload: 0,
    penetration: 0.1,
    note: 'Light spears thrown before closing in. They show up in saga battle descriptions and in graves.',
  },
  {
    id: 'viking-bow', name: 'Yew bow', culture: C, kind: 'weapon', slot: 'ranged', tier: 2, cost: 4,
    hands: 2, weight: 1.2, bands: { far: 1, reach: 0.4 },
    attacks: [{ type: 'thrust', power: 22 }], accuracy: 0.58, speed: 6, stamina: 6, ammo: 10, reload: 0,
    bleed: 1,
    note: 'Bows and arrowheads are common Viking-age finds. Archery mattered more than the popular image suggests.',
  },

  // ── Polearms ────────────────────────────────────────────
  {
    id: 'viking-spear', name: 'Spear', culture: C, kind: 'weapon', slot: 'long', tier: 1, cost: 3,
    hands: 1, weight: 2, bands: { reach: 1, close: 0.5 },
    attacks: [{ type: 'thrust', power: 20 }, { type: 'cut', power: 14 }], accuracy: 0.72, speed: 8, stamina: 6,
    gapFinding: 0.05,
    note: 'The most common Viking weapon. Long, often winged heads could cut as well as thrust. Used one-handed with a shield.',
  },
  {
    id: 'dane-axe', name: 'Dane axe', culture: C, kind: 'weapon', slot: 'long', tier: 2, cost: 5,
    hands: 2, weight: 2.5, bands: { reach: 1, close: 0.9, grapple: 0.1 },
    attacks: [{ type: 'cut', power: 35 }], accuracy: 0.7, speed: 6, stamina: 9,
    sunder: 0.25,
    note: 'Long two-handed axe. Late Viking age. Famous in Anglo-Saxon huscarls’ hands at Hastings in 1066.',
  },

  // ── Main weapons ────────────────────────────────────────
  {
    id: 'bearded-axe', name: 'Bearded axe', culture: C, kind: 'weapon', slot: 'main', tier: 1, cost: 3,
    hands: 1, weight: 1.2, bands: { reach: 0.2, close: 1, grapple: 0.3 },
    attacks: [{ type: 'cut', power: 25 }], accuracy: 0.73, speed: 7, stamina: 7,
    note: 'Cheap, common sidearm. The hooked “beard” could catch a shield rim.',
  },
  {
    id: 'viking-sword', name: 'Sword', culture: C, kind: 'weapon', slot: 'main', tier: 2, cost: 5,
    hands: 1, weight: 1.2, bands: { reach: 0.25, close: 1, grapple: 0.3 },
    attacks: [{ type: 'cut', power: 25 }, { type: 'thrust', power: 15 }], accuracy: 0.76, speed: 8, stamina: 7,
    bleed: 2,
    note: 'Expensive and high-status. Many warriors never owned one.',
  },
  {
    id: 'ulfberht', name: 'Ulfberht sword', culture: C, kind: 'weapon', slot: 'main', tier: 3, cost: 6,
    hands: 1, weight: 1.2, bands: { reach: 0.25, close: 1, grapple: 0.3 },
    attacks: [{ type: 'cut', power: 28 }, { type: 'thrust', power: 18 }], accuracy: 0.78, speed: 8, stamina: 7,
    parry: 0.12,
    note: 'Blades inscribed +VLFBERH+T. Some are unusually pure steel. Others carry the name but are lesser copies. The game lets a sound blade bind and parry better.',
  },

  // ── Dagger ──────────────────────────────────────────────
  {
    id: 'seax', name: 'Seax', culture: C, kind: 'weapon', slot: 'dagger', tier: 1, cost: 2,
    hands: 1, weight: 0.5, bands: { close: 0.5, grapple: 1 },
    attacks: [{ type: 'cut', power: 16 }, { type: 'thrust', power: 16 }], accuracy: 0.78, speed: 8, stamina: 5,
    gapFinding: 0.1,
    note: 'Single-edged knife, from small utility blades to near-swords.',
  },

  // ── Shield ──────────────────────────────────────────────
  {
    id: 'round-shield', name: 'Round shield', culture: C, kind: 'shield', slot: 'shield', tier: 1, cost: 3,
    block: 0.18, weight: 4,
    note: 'Planked wooden shield with a central iron boss, about 80–90 cm across.',
  },

  // ── Armor ───────────────────────────────────────────────
  {
    id: 'padded-tunic', name: 'Padded tunic', culture: C, kind: 'armor', slot: 'torso', tier: 1, cost: 2,
    material: 'padded', coverage: 0.85, weight: 3,
    note: 'Plausible and cheap, but there is little direct archaeological evidence for Viking-age padded armor.',
  },
  {
    id: 'byrnie', name: 'Mail byrnie', culture: C, kind: 'armor', slot: 'torso', tier: 2, cost: 3,
    material: 'mail', coverage: 0.85, weight: 9,
    fitted: 0.25,
    note: 'Mail shirt. Valuable enough that most fighters probably didn’t have one.',
  },
  {
    id: 'birka-lamellar', name: 'Birka lamellar', culture: C, kind: 'armor', slot: 'torso', tier: 3, cost: 6,
    material: 'lamellar', coverage: 0.85, weight: 8,
    fitted: 0.5,
    note: 'Lamellar plates found at the Birka garrison in Sweden, probably of eastern origin. A rare find, not standard kit. Laced plates move with the body.',
  },
  {
    id: 'gjermundbu', name: 'Spectacle helm', culture: C, kind: 'armor', slot: 'head', tier: 1, cost: 3,
    material: 'plate', coverage: 0.7, weight: 2,
    note: 'Modeled on the Gjermundbu helmet, the only near-complete Viking-age helmet found. No horns. Those are a 19th-century invention.',
  },
  {
    id: 'splint-vambraces', name: 'Splinted vambraces', culture: C, kind: 'armor', slot: 'arms', tier: 2, cost: 3,
    material: 'lamellar', coverage: 0.6, weight: 1.5,
    note: 'Iron splints riveted to leather, after the arm guards in the Valsgärde 8 boat grave in Sweden. That grave is from the Vendel period, a century or more before the Viking age; the game lets the style carry on.',
  },
  {
    id: 'splint-greaves', name: 'Splinted greaves', culture: C, kind: 'armor', slot: 'legs', tier: 2, cost: 3,
    material: 'lamellar', coverage: 0.6, weight: 2,
    note: 'Splinted shin guards from the same Valsgärde 8 grave. Rare even then: most Viking fighters wore wool leg wraps and nothing more.',
  },

  // ── Training ────────────────────────────────────────────
  {
    id: 'shield-drill', name: 'Shield work', culture: C, kind: 'perk', slot: 'perk', tier: 1, cost: 3,
    mods: { block: 0.07 }, effect: '+7% shield block.',
    note: 'Using the shield actively: binding, punching with the boss, covering the spear arm.',
  },
  {
    id: 'glima', name: 'Glíma', culture: C, kind: 'perk', slot: 'perk', tier: 2, cost: 4,
    mods: { grapple: 0.12, takedown: 0.4 }, effect: 'Clinch: +12% accuracy, +40% throw chance; better at holding or escaping it.',
    note: 'Norse wrestling. It appears in the sagas, though the modern sport was codified much later.',
  },
  {
    id: 'berserkergang', name: 'Berserkergang', culture: C, kind: 'perk', slot: 'perk', tier: 3, cost: 5,
    mods: { power: 0.2, defense: -0.05, staminaMax: 10 }, effect: '+20% damage, +10 max stamina, −5% defense.',
    note: 'Berserkers appear in sagas and skaldic poetry. What they actually were is debated, and much of the popular image comes later.',
  },
];
