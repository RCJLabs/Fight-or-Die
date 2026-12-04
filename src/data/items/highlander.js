/**
 * Highlander item pool, c. 1600–1746. Field meanings are documented in samurai.js.
 *
 * The clansmen of the Scottish Highlands, from the civil wars of the 1640s
 * to the last Jacobite rising, which ended at Culloden in 1746.
 */
const C = 'highlander';

export const HIGHLANDER_ITEMS = [
  // ── Ranged ──────────────────────────────────────────────
  {
    id: 'highland-pistol', name: 'Pistol', culture: C, kind: 'weapon', slot: 'ranged', tier: 1, cost: 3,
    hands: 1, weight: 1, bands: { far: 0.4, reach: 1 },
    attacks: [{ type: 'thrust', power: 34 }], accuracy: 0.55, speed: 5, stamina: 3,
    ammo: 2, reload: 2, misfire: 0.1, penetration: 0.3,
    note: 'All-steel pistol of the kind made at Doune, fired once in the charge and sometimes thrown after.',
  },
  {
    id: 'highland-musket', name: 'Firelock', culture: C, kind: 'weapon', slot: 'ranged', tier: 3, cost: 6,
    hands: 2, weight: 5, bands: { far: 1, reach: 0.6 },
    attacks: [{ type: 'thrust', power: 40 }], accuracy: 0.5, speed: 3, stamina: 3,
    ammo: 4, reload: 1, misfire: 0.1, penetration: 0.4,
    knockdown: 0.8,
    note: 'Flintlock musket. In the charge it was fired once, close, then dropped for the sword.',
  },

  // ── Polearm ─────────────────────────────────────────────
  {
    id: 'lochaber-axe', name: 'Lochaber axe', culture: C, kind: 'weapon', slot: 'long', tier: 2, cost: 4,
    hands: 2, weight: 3, bands: { reach: 1, close: 0.8 },
    attacks: [{ type: 'cut', power: 32 }, { type: 'thrust', power: 18 }], accuracy: 0.7, speed: 6, stamina: 9,
    note: 'Long-bladed axe on a pole, often with a hook at the top.',
  },

  // ── Main weapons ────────────────────────────────────────
  {
    id: 'broadsword', name: 'Broadsword', culture: C, kind: 'weapon', slot: 'main', tier: 1, cost: 4,
    hands: 1, weight: 1.3, bands: { reach: 0.3, close: 1, grapple: 0.3 },
    attacks: [{ type: 'cut', power: 28 }, { type: 'thrust', power: 18 }], accuracy: 0.77, speed: 8, stamina: 6,
    note: 'Basket-hilted broadsword: a straight blade with a steel cage over the hand. By the 1700s it was called the claymore too.',
  },
  {
    id: 'claymore', name: 'Claymore', culture: C, kind: 'weapon', slot: 'main', tier: 3, cost: 5,
    hands: 2, weight: 2.8, bands: { reach: 0.8, close: 1, grapple: 0.1 },
    attacks: [{ type: 'cut', power: 40 }, { type: 'thrust', power: 24 }], accuracy: 0.73, speed: 5, stamina: 9,
    penetration: 0.1,
    holdOff: 0.14,
    note: 'The claidheamh mòr, the great two-handed sword of the 1500s. By the 1640s it was old-fashioned; the game lets the Highlander buy it. The game lets its reach keep men off.',
  },

  // ── Dagger ──────────────────────────────────────────────
  {
    id: 'dirk', name: 'Dirk', culture: C, kind: 'weapon', slot: 'dagger', tier: 1, cost: 2,
    hands: 1, weight: 0.5, bands: { close: 0.4, grapple: 1 },
    attacks: [{ type: 'thrust', power: 18 }, { type: 'cut', power: 12 }], accuracy: 0.79, speed: 9, stamina: 4,
    gapFinding: 0.12,
    note: 'Long Highland dagger, held in the targe hand so the man could stab past its rim.',
  },

  // ── Shield ──────────────────────────────────────────────
  {
    id: 'targe', name: 'Targe', culture: C, kind: 'shield', slot: 'shield', tier: 1, cost: 3,
    block: 0.18, weight: 3.5,
    note: 'Round shield of wood covered in leather and studded with brass nails, sometimes with a spike at the center.',
  },

  // ── Armor ───────────────────────────────────────────────
  {
    id: 'belted-plaid', name: 'Belted plaid', culture: C, kind: 'armor', slot: 'torso', tier: 1, cost: 1,
    material: 'padded', coverage: 0.6, weight: 2.5,
    note: 'The féileadh mòr, a long wool plaid belted round the body. It protected little, and men threw it off to charge.',
  },
  {
    id: 'highland-mail', name: 'Mail shirt', culture: C, kind: 'armor', slot: 'torso', tier: 2, cost: 3,
    material: 'mail', coverage: 0.84, weight: 9,
    fitted: 0.25,
    note: 'Highland chiefs and the gallowglass wore mail shirts over padded coats into the 1600s; later almost none did.',
  },
  {
    id: 'steel-bonnet', name: 'Steel bonnet', culture: C, kind: 'armor', slot: 'head', tier: 2, cost: 3,
    material: 'plate', coverage: 0.68, weight: 2,
    note: 'Plain iron helmet, worn by some chiefs and gentlemen.',
  },

  // ── Training ────────────────────────────────────────────
  {
    id: 'backhold', name: 'Backhold wrestling', culture: C, kind: 'perk', slot: 'perk', tier: 1, cost: 3,
    mods: { grapple: 0.12, takedown: 0.3 }, effect: 'Clinch: +12% accuracy, +30% throw chance; better at holding or escaping it.',
    note: 'Wrestling chest to chest with the hands locked behind the other’s back, a contest at Scottish gatherings.',
  },
  {
    id: 'broadsword-school', name: 'Broadsword school', culture: C, kind: 'perk', slot: 'perk', tier: 2, cost: 4,
    mods: { accuracy: 0.03, defense: 0.03 }, effect: '+3% accuracy, +3% defense.',
    note: 'Fencing masters taught the broadsword. One, the Highland-born soldier Donald McBane, published his Expert Sword-Man’s Companion in 1728.',
  },
  {
    id: 'prestonpans', name: 'Prestonpans', culture: C, kind: 'perk', slot: 'perk', tier: 3, cost: 5,
    mods: { power: 0.12, defense: 0.04 }, effect: '+12% damage, +4% defense.',
    note: 'In 1745 the Jacobite Highlanders’ charge broke the government army at Prestonpans in minutes.',
  },
];
