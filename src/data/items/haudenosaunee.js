/**
 * Haudenosaunee item pool, c. 1500–1780. Field meanings are documented in samurai.js.
 *
 * The Five Nations of the Haudenosaunee Confederacy (the Mohawk, Oneida,
 * Onondaga, Cayuga and Seneca; the Tuscarora joined in the 1720s), in
 * today's New York. Early on they fought in wooden armor; once guns came,
 * they fought light. Mixing the two in one build is a simplification.
 */
const C = 'haudenosaunee';

export const HAUDENOSAUNEE_ITEMS = [
  // ── Ranged ──────────────────────────────────────────────
  {
    id: 'hau-bow', name: 'Bow', culture: C, kind: 'weapon', slot: 'ranged', tier: 1, cost: 3,
    hands: 2, weight: 1, bands: { far: 1, reach: 0.5 },
    attacks: [{ type: 'thrust', power: 21 }], accuracy: 0.56, speed: 7, stamina: 5, ammo: 10, reload: 0,
    note: 'Hickory or ash bow, the main missile until guns came.',
  },
  {
    id: 'hau-musket', name: 'Trade musket', culture: C, kind: 'weapon', slot: 'ranged', tier: 3, cost: 6,
    hands: 2, weight: 5, bands: { far: 1, reach: 0.6 },
    attacks: [{ type: 'thrust', power: 40 }], accuracy: 0.48, speed: 3, stamina: 3,
    ammo: 4, reload: 1, misfire: 0.15, penetration: 0.4,
    knockdown: 0.8,
    note: 'The Mohawk bought guns from Dutch traders at Fort Orange; by 1643 a Jesuit counted about 300 among them.',
  },

  // ── Main weapons ────────────────────────────────────────
  {
    id: 'ball-club', name: 'Ball-headed club', culture: C, kind: 'weapon', slot: 'main', tier: 1, cost: 3,
    hands: 1, weight: 1.2, bands: { reach: 0.1, close: 1, grapple: 0.4 },
    attacks: [{ type: 'blunt', power: 26 }], accuracy: 0.75, speed: 8, stamina: 6,
    note: 'Club carved from one piece of maple, the ball often cut from a burl, at the end of a curved shaft.',
  },
  {
    id: 'hau-hatchet', name: 'Trade hatchet', culture: C, kind: 'weapon', slot: 'main', tier: 2, cost: 4,
    hands: 1, weight: 0.9, bands: { reach: 0.15, close: 1, grapple: 0.4 },
    attacks: [{ type: 'cut', power: 27 }, { type: 'blunt', power: 18 }], accuracy: 0.76, speed: 9, stamina: 5,
    sunder: 0.25,
    note: 'Small iron axe bought from European traders: the tomahawk.',
  },
  {
    id: 'gunstock-club', name: 'Gunstock club', culture: C, kind: 'weapon', slot: 'main', tier: 3, cost: 5,
    hands: 1, weight: 1.4, bands: { reach: 0.2, close: 1, grapple: 0.3 },
    attacks: [{ type: 'blunt', power: 30 }, { type: 'cut', power: 22 }], accuracy: 0.75, speed: 7, stamina: 7,
    knockdown: 0.5,
    note: 'Club shaped like a musket’s stock, with an iron blade set into the angle. A heavy club’s blow could knock a man flat.',
  },

  // ── Dagger ──────────────────────────────────────────────
  {
    id: 'hau-knife', name: 'Knife', culture: C, kind: 'weapon', slot: 'dagger', tier: 1, cost: 2,
    hands: 1, weight: 0.3, bands: { close: 0.3, grapple: 1 },
    attacks: [{ type: 'thrust', power: 16 }, { type: 'cut', power: 14 }], accuracy: 0.8, speed: 9, stamina: 4,
    gapFinding: 0.1,
    note: 'Iron trade knife, worn in a sheath at the neck or belt.',
  },

  // ── Shield ──────────────────────────────────────────────
  {
    id: 'hau-shield', name: 'Shield', culture: C, kind: 'shield', slot: 'shield', tier: 1, cost: 2,
    block: 0.16, weight: 3.5,
    note: 'Shield of wood or hide, given up once guns made it useless.',
  },

  // ── Armor ───────────────────────────────────────────────
  {
    id: 'hau-slat-armor', name: 'Slat armor', culture: C, kind: 'armor', slot: 'torso', tier: 1, cost: 3,
    material: 'wood', coverage: 0.84, weight: 5.5,
    note: 'Wooden slats laced together with cord. In 1609 Champlain killed two Mohawk chiefs through it with one arquebus shot.',
  },

  // ── Training ────────────────────────────────────────────
  {
    id: 'lacrosse', name: 'Lacrosse', culture: C, kind: 'perk', slot: 'perk', tier: 1, cost: 3,
    mods: { accuracy: 0.02, staminaMax: 10 }, effect: '+2% accuracy, +10 max stamina.',
    note: 'The Creator’s Game, played across whole fields by hundreds at once. It hardened men for war.',
  },
  {
    id: 'war-trail', name: 'War trail', culture: C, kind: 'perk', slot: 'perk', tier: 2, cost: 4,
    mods: { power: 0.04, mobility: 0.05 }, effect: '+4% damage, better footwork (+2% dodge).',
    note: 'War parties travelled hundreds of kilometers on foot and by canoe to strike.',
  },
  {
    id: 'pine-tree-chief', name: 'Pine Tree Chief', culture: C, kind: 'perk', slot: 'perk', tier: 3, cost: 5,
    mods: { power: 0.1, defense: 0.08 }, effect: '+10% damage, +8% defense.',
    note: 'A man raised to lead by his own deeds rather than by his clan’s title.',
  },
];
