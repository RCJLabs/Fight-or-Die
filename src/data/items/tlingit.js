/**
 * Tlingit item pool, c. 1700–1850. Field meanings are documented in samurai.js.
 *
 * The Tlingit of the Northwest Coast, in today's southeast Alaska, who
 * fought each other in clan wars and the Russians at Sitka in 1802 and
 * 1804. Their armor was wood: the `wood` material in materials.js. They had
 * guns from the 1790s; the game leaves them out, as a musket served a warrior
 * who fights close worse than the bow did.
 */
const C = 'tlingit';

export const TLINGIT_ITEMS = [
  // ── Ranged ──────────────────────────────────────────────
  {
    id: 'tlingit-bow', name: 'Bow', culture: C, kind: 'weapon', slot: 'ranged', tier: 1, cost: 3,
    hands: 2, weight: 1, bands: { far: 1, reach: 0.5 },
    attacks: [{ type: 'thrust', power: 20 }], accuracy: 0.55, speed: 7, stamina: 5, ammo: 10, reload: 0,
    note: 'Wooden bow, used in war until guns replaced it.',
  },

  // ── Polearm ─────────────────────────────────────────────
  {
    id: 'tlingit-spear', name: 'Spear', culture: C, kind: 'weapon', slot: 'long', tier: 1, cost: 3,
    hands: 1, weight: 2, bands: { reach: 1, close: 0.5 },
    attacks: [{ type: 'thrust', power: 22 }], accuracy: 0.71, speed: 8, stamina: 6,
    gapFinding: 0.05,
    note: 'War spear with a head of bone, copper or iron.',
  },

  // ── Main weapons ────────────────────────────────────────
  {
    id: 'tlingit-club', name: 'War club', culture: C, kind: 'weapon', slot: 'main', tier: 1, cost: 3,
    hands: 1, weight: 1.2, bands: { reach: 0.1, close: 1, grapple: 0.4 },
    attacks: [{ type: 'blunt', power: 25 }], accuracy: 0.75, speed: 8, stamina: 6,
    note: 'Club of hard wood or stone, often carved with the owner’s crest.',
  },
  {
    id: 'whalebone-club', name: 'Whalebone club', culture: C, kind: 'weapon', slot: 'main', tier: 2, cost: 4,
    hands: 1, weight: 1.3, bands: { reach: 0.15, close: 1, grapple: 0.4 },
    attacks: [{ type: 'blunt', power: 30 }, { type: 'cut', power: 15 }], accuracy: 0.76, speed: 8, stamina: 6,
    knockdown: 0.35,
    note: 'Flat club cut from a whale’s jawbone, with a sharp edge.',
  },

  // ── Dagger ──────────────────────────────────────────────
  {
    id: 'double-dagger', name: 'Double dagger', culture: C, kind: 'weapon', slot: 'dagger', tier: 1, cost: 3,
    hands: 1, weight: 0.6, bands: { close: 0.6, grapple: 1 },
    attacks: [{ type: 'thrust', power: 22 }, { type: 'cut', power: 14 }], accuracy: 0.8, speed: 9, stamina: 5,
    gapFinding: 0.15,
    note: 'Fighting dagger of iron or copper with a blade at both ends of the grip, the upper one short, and a strap to bind it to the wrist.',
  },

  // ── Armor ───────────────────────────────────────────────
  {
    id: 'hide-tunic', name: 'Hide tunic', culture: C, kind: 'armor', slot: 'torso', tier: 1, cost: 2,
    material: 'padded', coverage: 0.86, weight: 3,
    note: 'Tunic of thick moose or elk hide, sometimes two or three layers. The game counts hide as padding.',
  },
  {
    id: 'slat-armor', name: 'Slat armor', culture: C, kind: 'armor', slot: 'torso', tier: 3, cost: 4,
    material: 'wood', coverage: 0.9, weight: 5.5,
    proof: true,
    note: 'Wooden slats and rods lashed together with sinew, worn over the hide tunic, to turn arrows and knives. Later accounts say Russian musket balls bounced off it; the evidence is secondhand. The game lets it turn the first shot or arrow.',
  },
  {
    id: 'war-helmet', name: 'War helmet', culture: C, kind: 'armor', slot: 'head', tier: 2, cost: 3,
    material: 'wood', coverage: 0.8, weight: 2.5,
    note: 'Carved from one block of wood in the shape of a crest animal or a face, with a wooden collar over the throat and lower face.',
  },

  // ── Training ────────────────────────────────────────────
  {
    id: 'winter-bathing', name: 'Winter bathing', culture: C, kind: 'perk', slot: 'perk', tier: 1, cost: 3,
    mods: { defense: 0.03, staminaMax: 5 }, effect: '+3% defense, +5 max stamina.',
    note: 'Boys and young men bathed in the winter sea and were switched with branches as they came out, to make them hard.',
  },
  {
    id: 'surprise-raid', name: 'Surprise raid', culture: C, kind: 'perk', slot: 'perk', tier: 2, cost: 4,
    mods: { firstStrike: 1 }, effect: 'First main-weapon attack at sword range: strikes first, +20% accuracy, +30% power.',
    note: 'War parties came by canoe and struck by surprise.',
  },
  {
    id: 'war-leader', name: 'Clan war leader', culture: C, kind: 'perk', slot: 'perk', tier: 3, cost: 5,
    mods: { power: 0.1, defense: 0.09 }, effect: '+10% damage, +9% defense.',
    note: 'Each clan went to war under its own leaders, to avenge its dead.',
  },
];
