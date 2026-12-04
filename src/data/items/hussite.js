/**
 * Hussite item pool, c. 1419–1434. Field meanings are documented in samurai.js.
 *
 * Bohemian religious rebels, largely peasants and townsmen, who beat five
 * crusades with wagon forts, farm-tool weapons and some of Europe's first
 * handguns used in numbers.
 */
const C = 'hussite';

export const HUSSITE_ITEMS = [
  // ── Ranged ──────────────────────────────────────────────
  {
    id: 'hussite-crossbow', name: 'Crossbow', culture: C, kind: 'weapon', slot: 'ranged', tier: 1, cost: 4,
    hands: 2, weight: 4, bands: { far: 1, reach: 0.5 },
    attacks: [{ type: 'thrust', power: 33 }], accuracy: 0.56, speed: 3, stamina: 4,
    ammo: 8, reload: 1, penetration: 0.25,
    note: 'Crossbowmen were a large part of the wagon-fort garrison.',
  },
  {
    id: 'pistala', name: 'Píšťala', culture: C, kind: 'weapon', slot: 'ranged', tier: 2, cost: 4,
    hands: 2, weight: 3, bands: { far: 1, reach: 0.6 },
    attacks: [{ type: 'thrust', power: 38 }], accuracy: 0.5, speed: 3, stamina: 3,
    ammo: 5, reload: 2, misfire: 0.15, penetration: 0.4,
    knockdown: 0.6,
    note: 'Early hand cannon. The word, meaning a pipe or whistle, is often given as the root of “pistol”.',
  },
  {
    id: 'hakovnice', name: 'Hákovnice', culture: C, kind: 'weapon', slot: 'ranged', tier: 3, cost: 7,
    hands: 2, weight: 6, bands: { far: 1, reach: 0.5 },
    attacks: [{ type: 'thrust', power: 48 }], accuracy: 0.5, speed: 3, stamina: 4,
    ammo: 5, reload: 2, misfire: 0.12, penetration: 0.5,
    knockdown: 0.8,
    note: 'Heavier gun with a hook under the barrel to brace on a wagon side and soak up the recoil, which also steadied the aim.',
  },

  // ── Polearms ────────────────────────────────────────────
  {
    id: 'war-flail', name: 'War flail', culture: C, kind: 'weapon', slot: 'long', tier: 1, cost: 3,
    hands: 2, weight: 2.5, bands: { reach: 0.8, close: 1 },
    attacks: [{ type: 'blunt', power: 30 }], accuracy: 0.65, speed: 6, stamina: 9,
    note: 'A threshing flail with an iron-studded swingle. Turned on armored knights from behind the wagons.',
  },
  {
    id: 'sudlice', name: 'Sudlice', culture: C, kind: 'weapon', slot: 'long', tier: 2, cost: 4,
    hands: 2, weight: 3, bands: { reach: 1, close: 0.6 },
    attacks: [{ type: 'thrust', power: 24 }, { type: 'cut', power: 18 }], accuracy: 0.71, speed: 7, stamina: 8,
    penetration: 0.1,
    holdOff: 0.09,
    note: 'Polearm with a long blade and a hook, probably descended from a farm tool.',
  },

  // ── Main weapons ────────────────────────────────────────
  {
    id: 'tesak', name: 'Tesák', culture: C, kind: 'weapon', slot: 'main', tier: 1, cost: 3,
    hands: 1, weight: 1.1, bands: { reach: 0.2, close: 1, grapple: 0.3 },
    attacks: [{ type: 'cut', power: 25 }, { type: 'thrust', power: 10 }], accuracy: 0.75, speed: 8, stamina: 6,
    note: 'Single-edged falchion or long knife, a cheap and common sidearm.',
  },
  {
    id: 'war-hammer', name: 'War hammer', culture: C, kind: 'weapon', slot: 'main', tier: 2, cost: 4,
    hands: 1, weight: 1.4, bands: { reach: 0.15, close: 1, grapple: 0.3 },
    attacks: [{ type: 'blunt', power: 27 }, { type: 'thrust', power: 15 }], accuracy: 0.72, speed: 7, stamina: 7,
    penetration: 0.15,
    sunder: 0.12,
    note: 'Hammer head on one side, spike on the other: an answer to plate.',
  },

  // ── Dagger ──────────────────────────────────────────────
  {
    id: 'hussite-dagger', name: 'Dagger', culture: C, kind: 'weapon', slot: 'dagger', tier: 1, cost: 2,
    hands: 1, weight: 0.4, bands: { close: 0.3, grapple: 1 },
    attacks: [{ type: 'thrust', power: 16 }, { type: 'cut', power: 10 }], accuracy: 0.79, speed: 9, stamina: 4,
    gapFinding: 0.15,
    note: 'Plain belt dagger.',
  },

  // ── Shield ──────────────────────────────────────────────
  {
    id: 'pavise', name: 'Pavise', culture: C, kind: 'shield', slot: 'shield', tier: 1, cost: 4,
    block: 0.23, weight: 7,
    note: 'Tall standing shield, often painted with the Hussite chalice. Made to be planted, not carried in a duel.',
  },

  // ── Armor ───────────────────────────────────────────────
  {
    id: 'hussite-gambeson', name: 'Gambeson', culture: C, kind: 'armor', slot: 'torso', tier: 1, cost: 2,
    material: 'padded', coverage: 0.88, weight: 4,
    note: 'Quilted linen coat, the armor most Hussite foot soldiers could get.',
  },
  {
    id: 'hussite-mail', name: 'Mail shirt', culture: C, kind: 'armor', slot: 'torso', tier: 2, cost: 2,
    material: 'mail', coverage: 0.84, weight: 9,
    fitted: 0.15,
    note: 'Older mail, often captured from crusader armies.',
  },
  {
    id: 'kettle-hat', name: 'Kettle hat', culture: C, kind: 'armor', slot: 'head', tier: 1, cost: 3,
    material: 'plate', coverage: 0.7, weight: 2,
    note: 'Wide-brimmed steel hat, good against blows from above and cheap to make.',
  },

  // ── Training ────────────────────────────────────────────
  {
    id: 'wagenburg', name: 'Wagon-fort drill', culture: C, kind: 'perk', slot: 'perk', tier: 1, cost: 3,
    mods: { rangedAccuracy: 0.05, defense: 0.03 }, effect: '+5% ranged accuracy, +3% defense.',
    note: 'Wagons chained into a fort, guns firing between them, then a sally when the attackers broke.',
  },
  {
    id: 'zizka', name: 'Žižka’s discipline', culture: C, kind: 'perk', slot: 'perk', tier: 2, cost: 4,
    mods: { accuracy: 0.04, power: 0.04 }, effect: '+4% accuracy, +4% damage.',
    note: 'Jan Žižka, a one-eyed (later blind) commander, wrote strict military rules for his brotherhood.',
  },
  {
    id: 'warriors-of-god', name: 'Warriors of God', culture: C, kind: 'perk', slot: 'perk', tier: 3, cost: 5,
    mods: { power: 0.1, staminaMax: 10 }, effect: '+10% damage, +10 max stamina.',
    note: 'Named for the Hussite battle hymn, said to have unnerved crusader armies before a blow was struck.',
  },
];
