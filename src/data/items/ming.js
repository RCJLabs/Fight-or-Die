/**
 * Ming soldier item pool, c. 1368–1644. Field meanings are documented in samurai.js.
 *
 * Much of the kit follows Qi Jiguang, the general who rebuilt Ming infantry
 * against coastal raiders in the 1550s–60s and wrote it down in the
 * Jixiao Xinshu.
 */
const C = 'ming';

export const MING_ITEMS = [
  // ── Ranged ──────────────────────────────────────────────
  {
    id: 'ming-crossbow', name: 'Crossbow', culture: C, kind: 'weapon', slot: 'ranged', tier: 1, cost: 4,
    hands: 2, weight: 3.5, bands: { far: 1, reach: 0.5 },
    attacks: [{ type: 'thrust', power: 32 }], accuracy: 0.6, speed: 3, stamina: 4,
    ammo: 8, reload: 1, penetration: 0.2,
    note: 'China used crossbows for some two thousand years. By the Ming they shared the field with guns.',
  },
  {
    id: 'ming-bow', name: 'Composite bow', culture: C, kind: 'weapon', slot: 'ranged', tier: 2, cost: 4,
    hands: 2, weight: 1.3, bands: { far: 1, reach: 0.4 },
    attacks: [{ type: 'thrust', power: 22 }], accuracy: 0.56, speed: 6, stamina: 6, ammo: 10, reload: 0,
    bleed: 1,
    note: 'Archery stayed part of the military exams through the whole dynasty.',
  },
  {
    id: 'niaochong', name: 'Niǎochòng', culture: C, kind: 'weapon', slot: 'ranged', tier: 3, cost: 7,
    hands: 2, weight: 4, bands: { far: 1, reach: 0.6 },
    attacks: [{ type: 'thrust', power: 44 }], accuracy: 0.57, speed: 3, stamina: 3,
    ammo: 6, reload: 2, misfire: 0.08, penetration: 0.45,
    knockdown: 0.8,
    note: '“Bird gun”: a matchlock built from Portuguese and Japanese models in the mid-1500s. Qi Jiguang rated it highly.',
  },

  // ── Polearms ────────────────────────────────────────────
  {
    id: 'qiang', name: 'Qiāng', culture: C, kind: 'weapon', slot: 'long', tier: 1, cost: 3,
    hands: 2, weight: 2.5, bands: { reach: 1, close: 0.5 },
    attacks: [{ type: 'thrust', power: 20 }], accuracy: 0.71, speed: 8, stamina: 6, gapFinding: 0.05,
    note: 'The spear, called the king of weapons in Chinese martial writing.',
  },
  {
    id: 'langxian', name: 'Lángxiǎn', culture: C, kind: 'weapon', slot: 'long', tier: 2, cost: 4,
    hands: 2, weight: 3.5, bands: { reach: 1, close: 0.7 },
    attacks: [{ type: 'thrust', power: 22 }, { type: 'cut', power: 13 }], accuracy: 0.76, speed: 7, stamina: 7,
    holdOff: 0.09,
    note: '“Wolf brush”: a bamboo spear left with its branches, which tangle a sword stroke. Qi Jiguang used it against swordsmen.',
  },

  // ── Main weapons ────────────────────────────────────────
  {
    id: 'dao', name: 'Dāo', culture: C, kind: 'weapon', slot: 'main', tier: 1, cost: 4,
    hands: 1, weight: 1.2, bands: { reach: 0.25, close: 1, grapple: 0.3 },
    attacks: [{ type: 'cut', power: 26 }, { type: 'thrust', power: 12 }], accuracy: 0.76, speed: 8, stamina: 6,
    note: 'Single-edged saber, the common soldier’s sword.',
  },
  {
    id: 'jian', name: 'Jiàn', culture: C, kind: 'weapon', slot: 'main', tier: 2, cost: 4,
    hands: 1, weight: 1, bands: { reach: 0.3, close: 1, grapple: 0.3 },
    attacks: [{ type: 'cut', power: 23 }, { type: 'thrust', power: 23 }], accuracy: 0.78, speed: 8, stamina: 6,
    gapFinding: 0.1,
    parry: 0.09,
    note: 'Straight double-edged sword. By the Ming more an officer’s and gentleman’s weapon than a soldier’s.',
  },
  {
    id: 'changdao', name: 'Chángdāo', culture: C, kind: 'weapon', slot: 'main', tier: 3, cost: 6,
    hands: 2, weight: 2, bands: { reach: 0.6, close: 1, grapple: 0.1 },
    attacks: [{ type: 'cut', power: 42 }, { type: 'thrust', power: 24 }], accuracy: 0.78, speed: 7, stamina: 7,
    penetration: 0.15,
    holdOff: 0.14,
    note: 'Long two-handed saber. Qi Jiguang adopted it after facing Japanese swordsmen, and drew on a captured Japanese manual.',
  },

  // ── Dagger ──────────────────────────────────────────────
  {
    id: 'bishou', name: 'Bǐshǒu', culture: C, kind: 'weapon', slot: 'dagger', tier: 1, cost: 2,
    hands: 1, weight: 0.3, bands: { close: 0.3, grapple: 1 },
    attacks: [{ type: 'thrust', power: 16 }, { type: 'cut', power: 11 }], accuracy: 0.8, speed: 9, stamina: 4,
    gapFinding: 0.12,
    note: 'Short double-edged dagger.',
  },

  // ── Shield ──────────────────────────────────────────────
  {
    id: 'tengpai', name: 'Rattan shield', culture: C, kind: 'shield', slot: 'shield', tier: 1, cost: 3,
    block: 0.17, weight: 2.5,
    note: 'Round shield of coiled rattan, light and tough. Rattan-shield men led Qi Jiguang’s squads with a saber in hand.',
  },

  // ── Armor ───────────────────────────────────────────────
  {
    id: 'mianjia', name: 'Cotton armor', culture: C, kind: 'armor', slot: 'torso', tier: 1, cost: 3,
    material: 'padded', coverage: 0.85, weight: 4,
    note: 'Coat of many layers of pressed cotton, studded with rivets. Cheap and widely issued.',
  },
  {
    id: 'ming-brigandine', name: 'Brigandine', culture: C, kind: 'armor', slot: 'torso', tier: 2, cost: 5,
    material: 'lamellar', coverage: 0.88, weight: 8,
    rank: 0.01,
    note: 'Iron plates riveted inside a cloth coat, the standard Ming armor. The game counts it as lamellar.',
  },
  {
    id: 'ming-helm', name: 'Iron helmet', culture: C, kind: 'armor', slot: 'head', tier: 1, cost: 3,
    material: 'plate', coverage: 0.72, weight: 2,
    note: 'Rounded helmet with a spike or plume tube and cloth or brigandine flaps over the neck.',
  },
  {
    id: 'ming-arm-guards', name: 'Brigandine sleeves', culture: C, kind: 'armor', slot: 'arms', tier: 2, cost: 3,
    material: 'lamellar', coverage: 0.68, weight: 2,
    note: 'Arm defenses built like the coat, plates inside cloth.',
  },

  // ── Training ────────────────────────────────────────────
  {
    id: 'jixiao-xinshu', name: 'New Treatise drill', culture: C, kind: 'perk', slot: 'perk', tier: 1, cost: 3,
    mods: { accuracy: 0.05 }, effect: '+5% accuracy.',
    note: 'Qi Jiguang’s Jixiao Xinshu (1560s) set out drills for every weapon in the squad.',
  },
  {
    id: 'mandarin-duck', name: 'Mandarin duck formation', culture: C, kind: 'perk', slot: 'perk', tier: 2, cost: 4,
    mods: { defense: 0.03, block: 0.03 }, effect: '+3% defense, +3% shield block.',
    note: 'A twelve-man squad of shields, wolf brushes, spears and short weapons covering each other.',
  },
  {
    id: 'frontier-veteran', name: 'Northern frontier veteran', culture: C, kind: 'perk', slot: 'perk', tier: 3, cost: 5,
    mods: { power: 0.1, staminaMax: 10 }, effect: '+10% damage, +10 max stamina.',
    note: 'Qi Jiguang later commanded on the northern frontier, near the rebuilt Great Wall.',
  },
];
