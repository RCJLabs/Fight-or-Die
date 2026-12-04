/**
 * Hawaiian item pool, c. 1700–1810. Field meanings are documented in samurai.js.
 *
 * The warriors of the Hawaiian chiefdoms, from the island wars to
 * Kamehameha I's unification of the islands, complete in 1810. They wore
 * no armor; chiefs wore feathers.
 */
const C = 'hawaiian';

export const HAWAIIAN_ITEMS = [
  // ── Ranged ──────────────────────────────────────────────
  {
    id: 'maa', name: 'Maʻa', culture: C, kind: 'weapon', slot: 'ranged', tier: 1, cost: 3,
    hands: 2, weight: 0.4, bands: { far: 1, reach: 0.3 },
    attacks: [{ type: 'blunt', power: 19 }], accuracy: 0.52, speed: 6, stamina: 5, ammo: 12, reload: 0,
    note: 'Sling of braided fiber, with stones ground smooth into an egg shape.',
  },
  {
    id: 'pikoi', name: 'Pīkoi', culture: C, kind: 'weapon', slot: 'ranged', tier: 2, cost: 3,
    hands: 1, weight: 1, bands: { far: 0.6, reach: 1, close: 0.4 },
    attacks: [{ type: 'blunt', power: 14 }], accuracy: 0.6, speed: 7, stamina: 5, ammo: 3, reload: 0,
    entangles: 0.6,
    knockdown: 0.18,
    note: 'Tripping weapon: a weight of stone or wood on a long cord, thrown to wrap round the legs or the weapon, and then a pull to bring the man in.',
  },

  // ── Polearms ────────────────────────────────────────────
  {
    id: 'ihe', name: 'ʻIhe', culture: C, kind: 'weapon', slot: 'long', tier: 1, cost: 3,
    hands: 1, weight: 1.8, bands: { reach: 1, close: 0.5 },
    attacks: [{ type: 'thrust', power: 21 }], accuracy: 0.72, speed: 8, stamina: 6,
    note: 'Short spear of hard wood, thrown or thrust.',
  },
  {
    id: 'pololu', name: 'Pololu', culture: C, kind: 'weapon', slot: 'long', tier: 2, cost: 4,
    hands: 2, weight: 4, bands: { reach: 1, close: 0.25 },
    attacks: [{ type: 'thrust', power: 25 }], accuracy: 0.7, speed: 7, stamina: 8,
    gapFinding: 0.05,
    holdOff: 0.05,
    note: 'Long spear of hard wood, 4 to 6 m, with no separate head.',
  },

  // ── Main weapons ────────────────────────────────────────
  {
    id: 'leiomano', name: 'Leiomano', culture: C, kind: 'weapon', slot: 'main', tier: 1, cost: 4,
    hands: 1, weight: 0.8, bands: { close: 0.8, grapple: 1 },
    attacks: [{ type: 'cut', power: 30 }, { type: 'blunt', power: 16 }], accuracy: 0.79, speed: 9, stamina: 5,
    brittle: 0.08,
    note: 'Short club of hard wood edged with sharks’ teeth, which cut like knives but chip on metal. Short enough to use at grips.',
  },

  // ── Dagger ──────────────────────────────────────────────
  {
    id: 'pahoa', name: 'Pāhoa', culture: C, kind: 'weapon', slot: 'dagger', tier: 1, cost: 2,
    hands: 1, weight: 0.3, bands: { close: 0.3, grapple: 1 },
    attacks: [{ type: 'thrust', power: 16 }, { type: 'cut', power: 12 }], accuracy: 0.8, speed: 9, stamina: 4,
    gapFinding: 0.12,
    note: 'Dagger of hard wood, sometimes set with sharks’ teeth, for the clinch.',
  },
  {
    id: 'shark-knife', name: 'Shark-tooth knife', culture: C, kind: 'weapon', slot: 'dagger', tier: 2, cost: 3,
    hands: 1, weight: 0.3, bands: { close: 0.4, grapple: 1 },
    attacks: [{ type: 'cut', power: 21 }, { type: 'thrust', power: 10 }], accuracy: 0.81, speed: 10, stamina: 4,
    brittle: 0.08,
    bleed: 2,
    note: 'A few sharks’ teeth lashed to a small grip, held in the fist to rip in close.',
  },

  // ── Armor ───────────────────────────────────────────────
  {
    id: 'mahiole', name: 'Mahiole', culture: C, kind: 'armor', slot: 'head', tier: 2, cost: 3,
    material: 'padded', coverage: 0.65, weight: 1,
    note: 'Crested helmet of wicker covered in feathers, worn by chiefs in battle. It said who you were more than it protected you.',
  },
  {
    id: 'ahu-ula', name: 'ʻAhu ʻula', culture: C, kind: 'armor', slot: 'torso', tier: 3, cost: 4,
    material: 'padded', coverage: 0.7, weight: 2,
    rank: 0.03,
    note: 'Feather cloak of the high chiefs, worn into battle: tens of thousands of feathers knotted onto a dense fiber net, which may have turned a glancing blow. The game says it does. Its mana, the game says, made its wearer harder to hit.',
  },

  // ── Training ────────────────────────────────────────────
  {
    id: 'lua', name: 'Lua', culture: C, kind: 'perk', slot: 'perk', tier: 1, cost: 3,
    mods: { grapple: 0.12, takedown: 0.4 }, effect: 'Clinch: +12% accuracy, +40% throw chance; better at holding or escaping it.',
    note: 'The Hawaiian art of fighting with the hands: locks, throws and bone-breaking, taught to chiefs and warriors.',
  },
  {
    id: 'spear-dodging', name: 'Spear dodging', culture: C, kind: 'perk', slot: 'perk', tier: 2, cost: 4,
    mods: { mobility: 0.15 }, effect: 'Better footwork (+6% dodge).',
    note: 'Warriors trained to dodge, parry or catch spears thrown at them. Kamehameha was famed for it.',
  },
  {
    id: 'kamehameha-army', name: 'Kamehameha’s army', culture: C, kind: 'perk', slot: 'perk', tier: 3, cost: 5,
    mods: { power: 0.1, defense: 0.11 }, effect: '+10% damage, +11% defense.',
    note: 'The army that unified the islands, from the Big Island to Oʻahu in 1795; Kauaʻi submitted in 1810.',
  },
];
