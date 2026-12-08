/**
 * Samurai item pool. Spans roughly the Genpei War (1180s) to the end of the
 * Sengoku period (1600). Mixing early and late gear in one build is a known
 * simplification.
 *
 * Weapon fields:
 *   bands       effectiveness (0–1) at each range band; missing = unusable there
 *   attacks     damage type + power; the AI picks the best one against the armor it's hitting
 *   accuracy    base hit chance before defense
 *   speed       initiative when both fighters attack in the same tick
 *   stamina     cost per attack (scaled up by carried weight)
 *   gapFinding  extra chance a thrust slips past armor coverage
 *   penetration fraction of the armor's damage reduction ignored
 *   ammo / reload / misfire for ranged weapons
 */
const C = 'samurai';

export const SAMURAI_ITEMS = [
  // ── Ranged ──────────────────────────────────────────────
  {
    id: 'yumi', name: 'Yumi', culture: C, kind: 'weapon', slot: 'ranged', tier: 1, cost: 4,
    hands: 2, weight: 1.5, bands: { far: 1, reach: 0.4 },
    attacks: [{ type: 'thrust', power: 22 }], accuracy: 0.55, speed: 6, stamina: 6,
    ammo: 10, reload: 0,
    note: 'Tall asymmetric bow. Samurai began as mounted archers. “The way of horse and bow” is older than the sword’s fame.',
  },
  {
    id: 'tanegashima', name: 'Tanegashima', culture: C, kind: 'weapon', slot: 'ranged', tier: 3, cost: 7,
    hands: 2, weight: 4, bands: { far: 1, reach: 0.6 },
    attacks: [{ type: 'thrust', power: 44 }], accuracy: 0.52, speed: 3, stamina: 3,
    ammo: 6, reload: 2, misfire: 0.1, penetration: 0.5,
    knockdown: 0.8,
    note: 'Matchlock arquebus, copied from Portuguese guns after 1543. Slow to reload and can misfire, but punches through armor.',
  },

  // ── Polearms ────────────────────────────────────────────
  {
    id: 'yari', name: 'Yari', culture: C, kind: 'weapon', slot: 'long', tier: 1, cost: 3,
    hands: 2, weight: 2.5, bands: { reach: 1, close: 0.5 },
    attacks: [{ type: 'thrust', power: 22 }], accuracy: 0.7, speed: 8, stamina: 7, gapFinding: 0.05,
    note: 'Straight spear. By the Sengoku period it was a main battlefield weapon for samurai and foot soldiers alike.',
  },
  {
    id: 'naginata', name: 'Naginata', culture: C, kind: 'weapon', slot: 'long', tier: 2, cost: 5,
    hands: 2, weight: 3, bands: { reach: 1, close: 0.7 },
    attacks: [{ type: 'cut', power: 30 }, { type: 'thrust', power: 16 }], accuracy: 0.72, speed: 6, stamina: 9,
    bleed: 2,
    note: 'Curved blade on a long shaft. Sweeping cuts that keep working as the range closes.',
  },

  // ── Main weapons ────────────────────────────────────────
  {
    id: 'katana', name: 'Katana', culture: C, kind: 'weapon', slot: 'main', tier: 1, cost: 4,
    hands: 2, weight: 1.2, bands: { reach: 0.3, close: 1, grapple: 0.3 },
    attacks: [{ type: 'cut', power: 27 }, { type: 'thrust', power: 18 }], accuracy: 0.76, speed: 8, stamina: 7,
    note: 'Superb cutting sword. Against lamellar and plate, cuts struggle. Aim for the gaps.',
  },
  {
    id: 'kanabo', name: 'Kanabō', culture: C, kind: 'weapon', slot: 'main', tier: 2, cost: 5,
    hands: 2, weight: 4, bands: { reach: 0.4, close: 1, grapple: 0.2 },
    attacks: [{ type: 'blunt', power: 34 }], accuracy: 0.66, speed: 5, stamina: 8,
    knockdown: 0.35,
    note: 'Iron-studded war club. It appears in medieval war tales and art; how widely it was actually used is debated.',
  },
  {
    id: 'nodachi', name: 'Nodachi', culture: C, kind: 'weapon', slot: 'main', tier: 3, cost: 5,
    hands: 2, weight: 2.5, bands: { reach: 0.8, close: 1, grapple: 0.1 },
    attacks: [{ type: 'cut', power: 36 }, { type: 'thrust', power: 20 }], accuracy: 0.72, speed: 5, stamina: 9,
    penetration: 0.15,
    holdOff: 0.14,
    note: 'Oversized field sword. Carried in the 14th century. Exactly how it was used in battle is debated. The game lets its length keep men off.',
  },

  // ── Daggers ─────────────────────────────────────────────
  {
    id: 'tanto', name: 'Tantō', culture: C, kind: 'weapon', slot: 'dagger', tier: 1, cost: 2,
    hands: 1, weight: 0.3, bands: { close: 0.3, grapple: 1 },
    attacks: [{ type: 'thrust', power: 16 }, { type: 'cut', power: 10 }], accuracy: 0.8, speed: 9, stamina: 4,
    gapFinding: 0.15,
    note: 'Short blade for the clinch, where armored fights were often finished.',
  },
  {
    id: 'yoroi-doshi', name: 'Yoroi-dōshi', culture: C, kind: 'weapon', slot: 'dagger', tier: 2, cost: 4,
    hands: 1, weight: 0.5, bands: { close: 0.3, grapple: 1 },
    attacks: [{ type: 'thrust', power: 20 }], accuracy: 0.78, speed: 8, stamina: 5,
    gapFinding: 0.25, penetration: 0.2,
    sunder: 0.12,
    note: '“Armor piercer.” A thick-spined tantō built to force its way through armor gaps.',
  },

  // ── Armor ───────────────────────────────────────────────
  {
    id: 'do-maru', name: 'Dō-maru', culture: C, kind: 'armor', slot: 'torso', tier: 1, cost: 3,
    material: 'lamellar', coverage: 0.85, weight: 7,
    note: 'Wrap-around lamellar cuirass of laced lacquered scales. Lighter and closer-fitting than the older ō-yoroi.',
  },
  {
    id: 'tosei-gusoku', name: 'Tōsei-gusoku', culture: C, kind: 'armor', slot: 'torso', tier: 3, cost: 6,
    material: 'plate', coverage: 0.92, weight: 9,
    proof: true,
    note: '“Modern armor” of the Sengoku period, with solid iron plates. Some were proof-tested against matchlock fire.',
  },
  {
    id: 'kabuto', name: 'Kabuto', culture: C, kind: 'armor', slot: 'head', tier: 1, cost: 3,
    material: 'plate', coverage: 0.75, weight: 2.5,
    note: 'Riveted iron helmet with a neck guard. The face stays partly exposed without a menpō mask.',
  },
  {
    id: 'kote', name: 'Kote', culture: C, kind: 'armor', slot: 'arms', tier: 1, cost: 2,
    material: 'mail', coverage: 0.75, weight: 1.5,
    note: 'Armored sleeves: mail and small plates sewn onto cloth.',
  },
  {
    id: 'suneate-haidate', name: 'Suneate & haidate', culture: C, kind: 'armor', slot: 'legs', tier: 2, cost: 3,
    material: 'lamellar', coverage: 0.7, weight: 3,
    note: 'Splinted shin guards and an armored apron for the thighs.',
  },

  // ── Training ────────────────────────────────────────────
  {
    id: 'kyujutsu', name: 'Kyūjutsu', culture: C, kind: 'perk', slot: 'perk', tier: 1, cost: 3,
    mods: { rangedAccuracy: 0.1 }, effect: '+10% ranged accuracy.',
    note: 'Formal archery training.',
  },
  {
    id: 'iaijutsu', name: 'Iaijutsu', culture: C, kind: 'perk', slot: 'perk', tier: 2, cost: 4,
    mods: { firstStrike: 1, accuracy: 0.03 },
    effect: '+3% accuracy. First main-weapon attack at sword range: strikes first, +20% accuracy, +30% power.',
    note: 'Drawing and cutting in one motion. It became formal schools in the late 1500s.',
  },
  {
    id: 'yoroi-kumiuchi', name: 'Yoroi kumiuchi', culture: C, kind: 'perk', slot: 'perk', tier: 2, cost: 4,
    mods: { grapple: 0.12, takedown: 0.4 }, effect: 'Clinch: +12% accuracy, +40% throw chance; better at holding or escaping it.',
    note: 'Grappling in armor on the battlefield, one root of later jūjutsu.',
  },
  {
    id: 'sengoku-veteran', name: 'Sengoku veteran', culture: C, kind: 'perk', slot: 'perk', tier: 3, cost: 5,
    mods: { power: 0.12, defense: 0.07 }, effect: '+12% damage, +7% defense.',
    note: 'The Sengoku period (c. 1467–1615) was more than a century of near-constant war between rival lords.',
  },
  {
    id: 'kiso-horse', name: 'Kiso horse', culture: C, kind: 'perk', slot: 'perk', tier: 2, cost: 5, mount: 'kiso-horse',
    effect: 'Opens mounted; shoots, then charges on the second tick. The charge lands surer and harder and can knock them down.',
    note: 'Japan’s native horses were small and sturdy; the early samurai fought as mounted archers first.',
  },
];
