/**
 * Landsknecht item pool, c. 1486–1600. Field meanings are documented in samurai.js.
 *
 * German mercenary pikemen of the Renaissance, known for slashed, puffed
 * clothes and for selling their service to whoever paid.
 */
const C = 'landsknecht';

export const LANDSKNECHT_ITEMS = [
  // ── Ranged ──────────────────────────────────────────────
  {
    id: 'arquebus', name: 'Arquebus', culture: C, kind: 'weapon', slot: 'ranged', tier: 3, cost: 7,
    hands: 2, weight: 5, bands: { far: 1, reach: 0.6 },
    attacks: [{ type: 'thrust', power: 44 }], accuracy: 0.54, speed: 3, stamina: 3,
    ammo: 6, reload: 2, misfire: 0.1, penetration: 0.5,
    knockdown: 0.8,
    note: 'Matchlock long gun. “Pike and shot” companies paired gunners with pikemen.',
  },

  // ── Polearms ────────────────────────────────────────────
  {
    id: 'pike', name: 'Pike', culture: C, kind: 'weapon', slot: 'long', tier: 1, cost: 3,
    hands: 2, weight: 5, bands: { reach: 1, close: 0.25 },
    attacks: [{ type: 'thrust', power: 25 }], accuracy: 0.7, speed: 7, stamina: 8, gapFinding: 0.05,
    note: 'Five metres of ash. Built for blocks of men, not duels; once an enemy is inside its point, it is a burden.',
  },
  {
    id: 'ls-halberd', name: 'Halberd', culture: C, kind: 'weapon', slot: 'long', tier: 2, cost: 5,
    hands: 2, weight: 3, bands: { reach: 1, close: 0.8 },
    attacks: [{ type: 'cut', power: 32 }, { type: 'thrust', power: 20 }], accuracy: 0.7, speed: 6, stamina: 9,
    penetration: 0.1,
    sunder: 0.18,
    note: 'Axe blade, spike and hook on a two-metre haft. Halberdiers fought in the middle of the pike block.',
  },

  // ── Main weapons ────────────────────────────────────────
  {
    id: 'katzbalger', name: 'Katzbalger', culture: C, kind: 'weapon', slot: 'main', tier: 1, cost: 3,
    hands: 1, weight: 1, bands: { reach: 0.15, close: 1, grapple: 0.4 },
    attacks: [{ type: 'cut', power: 24 }, { type: 'thrust', power: 16 }], accuracy: 0.77, speed: 8, stamina: 6,
    note: 'Short broad sword with an S-shaped guard, for the press of a pike fight. The name may mean “cat-skinner” or “brawler”.',
  },
  {
    id: 'zweihander', name: 'Zweihänder', culture: C, kind: 'weapon', slot: 'main', tier: 3, cost: 5,
    hands: 2, weight: 3.2, bands: { reach: 0.9, close: 1, grapple: 0.1 },
    attacks: [{ type: 'cut', power: 36 }, { type: 'thrust', power: 24 }], accuracy: 0.72, speed: 5, stamina: 9,
    penetration: 0.1,
    holdOff: 0.14,
    note: 'Huge two-handed sword. Men who carried it in the front rank earned double pay as Doppelsöldner.',
  },

  // ── Dagger ──────────────────────────────────────────────
  {
    id: 'ls-dagger', name: 'Landsknecht dagger', culture: C, kind: 'weapon', slot: 'dagger', tier: 1, cost: 2,
    hands: 1, weight: 0.5, bands: { close: 0.3, grapple: 1 },
    attacks: [{ type: 'thrust', power: 17 }, { type: 'cut', power: 11 }], accuracy: 0.79, speed: 9, stamina: 4,
    gapFinding: 0.15,
    note: 'Heavy dagger with a waisted grip, worn in a decorated sheath.',
  },

  // ── Armor ───────────────────────────────────────────────
  {
    id: 'slashed-doublet', name: 'Slashed doublet', culture: C, kind: 'armor', slot: 'torso', tier: 1, cost: 2,
    material: 'padded', coverage: 0.78, weight: 2.5,
    note: 'Puffed and slashed clothes, exempt from sumptuary laws for soldiers. Counting it as armor is a liberty.',
  },
  {
    id: 'half-armor', name: 'Half armor', culture: C, kind: 'armor', slot: 'torso', tier: 2, cost: 5,
    material: 'plate', coverage: 0.82, weight: 8,
    fitted: 0.15,
    note: 'Breast- and backplate with tassets, the kit of front-rank men who could afford it.',
  },
  {
    id: 'burgonet', name: 'Burgonet', culture: C, kind: 'armor', slot: 'head', tier: 1, cost: 3,
    material: 'plate', coverage: 0.7, weight: 2,
    note: 'Open helmet with a peak, a comb and cheek pieces.',
  },
  {
    id: 'ls-arm-harness', name: 'Arm harness', culture: C, kind: 'armor', slot: 'arms', tier: 2, cost: 3,
    material: 'plate', coverage: 0.65, weight: 2,
    note: 'Pauldrons and vambraces for the best-equipped front-rank men.',
  },
  {
    id: 'ls-tassets', name: 'Tassets', culture: C, kind: 'armor', slot: 'legs', tier: 2, cost: 3,
    material: 'plate', coverage: 0.55, weight: 3,
    note: 'Plates hanging from the breastplate over the thighs. Lower legs stayed in hose.',
  },

  // ── Training ────────────────────────────────────────────
  {
    id: 'pike-drill', name: 'Pike drill', culture: C, kind: 'perk', slot: 'perk', tier: 1, cost: 3,
    mods: { accuracy: 0.04, defense: 0.02 }, effect: '+4% accuracy, +2% defense.',
    note: 'Push of pike was learned in the ranks, by drill and by doing.',
  },
  {
    id: 'doppelsoldner', name: 'Doppelsöldner', culture: C, kind: 'perk', slot: 'perk', tier: 2, cost: 4,
    mods: { power: 0.1 }, effect: '+10% damage.',
    note: 'Double-pay men: veterans, two-handed swordsmen and the best armored, placed where the fighting was hardest.',
  },
  {
    id: 'forlorn-hope', name: 'Forlorn hope', culture: C, kind: 'perk', slot: 'perk', tier: 3, cost: 5,
    mods: { power: 0.12, staminaMax: 10, defense: -0.03 }, effect: '+12% damage, +10 max stamina, −3% defense.',
    note: 'The Verlorener Haufen led assaults. Volunteers, often after loot or a pardon.',
  },
];
