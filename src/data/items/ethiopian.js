/**
 * Ethiopian item pool, c. 1500–1896. Field meanings are documented in samurai.js.
 * `hooksShield`: the share of a shield's block a blade gets round (the shotel).
 *
 * From the wars with Adal in the 1530s, when Portuguese musketeers came to
 * help, to Menelik II's victory over Italy at Adwa in 1896.
 */
const C = 'ethiopian';

export const ETHIOPIAN_ITEMS = [
  // ── Ranged ──────────────────────────────────────────────
  {
    id: 'eth-javelins', name: 'Throwing spears', culture: C, kind: 'weapon', slot: 'ranged', tier: 1, cost: 3,
    hands: 1, weight: 2, bands: { far: 0.8, reach: 1 },
    attacks: [{ type: 'thrust', power: 24 }], accuracy: 0.55, speed: 6, stamina: 6, ammo: 3, reload: 0,
    penetration: 0.1,
    note: 'Light spears carried with the shield, thrown before closing in.',
  },
  {
    id: 'eth-musket', name: 'Musket', culture: C, kind: 'weapon', slot: 'ranged', tier: 3, cost: 6,
    hands: 2, weight: 5, bands: { far: 1, reach: 0.6 },
    attacks: [{ type: 'thrust', power: 40 }], accuracy: 0.48, speed: 3, stamina: 3,
    ammo: 4, reload: 1, misfire: 0.15, penetration: 0.4,
    knockdown: 0.8,
    note: 'Portuguese musketeers came in 1541 to fight Adal. Guns stayed scarce for centuries; then emperors bought them by the thousand, and at Adwa in 1896 some 80,000 men carried rifles.',
  },

  // ── Polearm ─────────────────────────────────────────────
  {
    id: 'tor', name: 'Ṭor', culture: C, kind: 'weapon', slot: 'long', tier: 1, cost: 3,
    hands: 1, weight: 2, bands: { reach: 1, close: 0.5 },
    attacks: [{ type: 'thrust', power: 22 }, { type: 'cut', power: 12 }], accuracy: 0.72, speed: 8, stamina: 6,
    gapFinding: 0.05,
    note: 'The spear, the commonest weapon of an Ethiopian army. In Amharic the same word, ṭor, also means war and army.',
  },

  // ── Main weapons ────────────────────────────────────────
  {
    id: 'shotel', name: 'Shotel', culture: C, kind: 'weapon', slot: 'main', tier: 1, cost: 4,
    hands: 1, weight: 1.2, bands: { reach: 0.3, close: 1, grapple: 0.2 },
    attacks: [{ type: 'thrust', power: 23 }, { type: 'cut', power: 18 }], accuracy: 0.75, speed: 8, stamina: 6,
    hooksShield: 0.5,
    note: 'Sickle-curved sword. It is often said the curve was made to reach round a shield and strike the man behind it; how it was really used is little recorded. The game lets only half a shield’s block count against it.',
  },
  {
    id: 'gorade', name: 'Gorade', culture: C, kind: 'weapon', slot: 'main', tier: 2, cost: 4,
    hands: 1, weight: 1.2, bands: { reach: 0.3, close: 1, grapple: 0.3 },
    attacks: [{ type: 'cut', power: 28 }, { type: 'thrust', power: 14 }], accuracy: 0.77, speed: 8, stamina: 6,
    bleed: 4,
    note: 'Gorade is Amharic for sword: a straight or gently curved blade, often imported and given an Ethiopian hilt.',
  },

  // ── Dagger ──────────────────────────────────────────────
  {
    id: 'eth-knife', name: 'Curved knife', culture: C, kind: 'weapon', slot: 'dagger', tier: 1, cost: 2,
    hands: 1, weight: 0.4, bands: { close: 0.3, grapple: 1 },
    attacks: [{ type: 'thrust', power: 17 }, { type: 'cut', power: 13 }], accuracy: 0.8, speed: 9, stamina: 4,
    gapFinding: 0.1,
    note: 'A curved knife worn at the belt, like the jile of the Afar of the lowlands.',
  },

  // ── Shields ─────────────────────────────────────────────
  {
    id: 'gasha', name: 'Gasha', culture: C, kind: 'shield', slot: 'shield', tier: 1, cost: 3,
    block: 0.18, weight: 3,
    note: 'Round, domed shield of hippopotamus hide, often embossed.',
  },
  {
    id: 'silver-gasha', name: 'Silver-mounted shield', culture: C, kind: 'shield', slot: 'shield', tier: 3, cost: 5,
    block: 0.21, weight: 3.5,
    rank: 0.03,
    note: 'A hide shield faced with velvet and mounted in silver or silver-gilt, a mark of rank. The game says the rank it showed made its bearer harder to hit.',
  },

  // ── Armor ───────────────────────────────────────────────
  {
    id: 'lamd', name: 'Lämd', culture: C, kind: 'armor', slot: 'torso', tier: 1, cost: 2,
    material: 'padded', coverage: 0.6, weight: 1.5,
    note: 'Cape of lion skin, later of velvet trimmed with lion’s mane, given by the emperor to his nobles. It protects little.',
  },
  {
    id: 'eth-mail', name: 'Mail shirt', culture: C, kind: 'armor', slot: 'torso', tier: 2, cost: 4,
    material: 'mail', coverage: 0.86, weight: 9,
    fitted: 0.15,
    note: 'Nobles wore mail shirts in the wars of the 1500s. Few soldiers had any armor at all.',
  },
  {
    id: 'anfarro', name: 'Anfarro', culture: C, kind: 'armor', slot: 'head', tier: 1, cost: 2,
    material: 'padded', coverage: 0.6, weight: 1,
    note: 'Headdress of lion’s mane, an honor the emperor gave to great warriors. It protects little.',
  },

  // ── Training ────────────────────────────────────────────
  {
    id: 'gugs', name: 'Gugs', culture: C, kind: 'perk', slot: 'perk', tier: 1, cost: 3,
    mods: { accuracy: 0.04 }, effect: '+4% accuracy.',
    note: 'A mounted game of mock combat: riders hurl blunt lances at each other and catch them on their shields.',
  },
  {
    id: 'fukera', name: 'Fukera', culture: C, kind: 'perk', slot: 'perk', tier: 2, cost: 4,
    mods: { power: 0.08, accuracy: 0.02 }, effect: '+8% damage, +2% accuracy.',
    note: 'The warrior’s boast before battle, called out before his lord: who he is, and what he will do. War songs, shilela, were sung too.',
  },
  {
    id: 'chewa', name: 'Chewa', culture: C, kind: 'perk', slot: 'perk', tier: 3, cost: 5,
    mods: { power: 0.1, defense: 0.04 }, effect: '+10% damage, +4% defense.',
    note: 'The chewa regiments: warriors granted land in return for service, strongest in the medieval empire. One still fought at Adwa.',
  },
];
