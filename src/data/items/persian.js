/**
 * Achaemenid Persian item pool, c. 550–330 BC. Field meanings are documented in samurai.js.
 *
 * Herodotus is the main source for the Immortals. He was Greek and writing
 * about Greece's great enemy, so details are hedged in the notes.
 */
const C = 'persian';

export const PERSIAN_ITEMS = [
  // ── Ranged ──────────────────────────────────────────────
  {
    id: 'persian-bow', name: 'Composite bow', culture: C, kind: 'weapon', slot: 'ranged', tier: 1, cost: 4,
    hands: 2, weight: 1.2, bands: { far: 1, reach: 0.4 },
    attacks: [{ type: 'thrust', power: 21 }], accuracy: 0.55, speed: 6, stamina: 6, ammo: 12, reload: 0,
    note: 'Herodotus says the Immortals carried large bows and reed arrows. Persian battle opened with arrow storms.',
  },
  {
    id: 'persian-sling', name: 'Sling', culture: C, kind: 'weapon', slot: 'ranged', tier: 2, cost: 3,
    hands: 2, weight: 0.4, bands: { far: 1, reach: 0.3 },
    attacks: [{ type: 'blunt', power: 19 }], accuracy: 0.55, speed: 6, stamina: 5, ammo: 12, reload: 0,
    knockdown: 0.35,
    note: 'Persian armies used slingers widely. Xenophon complains their range outmatched his own troops’.',
  },

  // ── Polearm ─────────────────────────────────────────────
  {
    id: 'persian-spear', name: 'Short spear', culture: C, kind: 'weapon', slot: 'long', tier: 1, cost: 3,
    hands: 1, weight: 1.8, bands: { reach: 1, close: 0.6 },
    attacks: [{ type: 'thrust', power: 20 }], accuracy: 0.72, speed: 8, stamina: 6,
    note: 'Shorter than a Greek spear, with a ball counterweight at the butt. The elite thousand had golden “apples”.',
  },

  // ── Main weapons ────────────────────────────────────────
  {
    id: 'akinakes', name: 'Akinakes', culture: C, kind: 'weapon', slot: 'main', tier: 1, cost: 3,
    hands: 1, weight: 0.7, bands: { reach: 0.1, close: 1, grapple: 0.6 },
    attacks: [{ type: 'thrust', power: 18 }, { type: 'cut', power: 16 }], accuracy: 0.78, speed: 9, stamina: 5,
    gapFinding: 0.08,
    note: 'Short straight sword of Scythian origin, worn on the right hip.',
  },
  {
    id: 'sagaris', name: 'Sagaris', culture: C, kind: 'weapon', slot: 'main', tier: 2, cost: 3,
    hands: 1, weight: 1.2, bands: { reach: 0.2, close: 1, grapple: 0.3 },
    attacks: [{ type: 'cut', power: 24 }, { type: 'thrust', power: 16 }], accuracy: 0.73, speed: 7, stamina: 7,
    penetration: 0.15,
    sunder: 0.12,
    note: 'Light battle axe with a blade or hammer on one side and a spike on the other, from the steppe peoples.',
  },
  {
    id: 'kopis-persian', name: 'Cavalry saber', culture: C, kind: 'weapon', slot: 'main', tier: 3, cost: 6,
    hands: 1, weight: 1.3, bands: { reach: 0.25, close: 1, grapple: 0.3 },
    attacks: [{ type: 'cut', power: 30 }, { type: 'thrust', power: 10 }], accuracy: 0.75, speed: 7, stamina: 7,
    bleed: 5,
    note: 'Forward-curving cutting sword. Xenophon recommends it for horsemen; its use by Persian foot is a guess.',
  },

  // ── Shields ─────────────────────────────────────────────
  {
    id: 'spara', name: 'Spara', culture: C, kind: 'shield', slot: 'shield', tier: 1, cost: 3,
    block: 0.18, weight: 3,
    note: 'Large wicker shield. At Plataea the Persians set their spara up as a wall and shot from behind it.',
  },

  // ── Armor ───────────────────────────────────────────────
  {
    id: 'persian-tunic', name: 'Quilted tunic', culture: C, kind: 'armor', slot: 'torso', tier: 1, cost: 2,
    material: 'padded', coverage: 0.82, weight: 2.5,
    note: 'Sleeved tunic over trousers. Calling it padded armor is generous.',
  },
  {
    id: 'persian-scale', name: 'Iron scale shirt', culture: C, kind: 'armor', slot: 'torso', tier: 2, cost: 3,
    material: 'lamellar', coverage: 0.86, weight: 8,
    rank: 0.02,
    note: 'Herodotus says the Persians wore iron scale like fish scales under their tunics. The game counts it as lamellar.',
  },
  {
    id: 'tiara', name: 'Felt tiara', culture: C, kind: 'armor', slot: 'head', tier: 1, cost: 1,
    material: 'padded', coverage: 0.6, weight: 0.5,
    note: 'Soft felt cap that could be wrapped over the face against dust. Protection was slight.',
  },
  {
    id: 'persian-helm', name: 'Bronze helmet', culture: C, kind: 'armor', slot: 'head', tier: 3, cost: 4,
    material: 'bronze', coverage: 0.72, weight: 2,
    steady: true,
    note: 'Some Persian troops and allies wore metal helmets; the Immortals in the palace reliefs do not. The game says a metal helmet keeps a head blow from stunning.',
  },

  // ── Training ────────────────────────────────────────────
  {
    id: 'ride-shoot-truth', name: 'Ride, shoot, speak true', culture: C, kind: 'perk', slot: 'perk', tier: 1, cost: 3,
    mods: { rangedAccuracy: 0.06, accuracy: 0.02 }, effect: '+6% ranged accuracy, +2% accuracy.',
    note: 'Herodotus says Persian boys were taught three things: to ride, to shoot, and to tell the truth.',
  },
  {
    id: 'spara-wall', name: 'Shield wall', culture: C, kind: 'perk', slot: 'perk', tier: 2, cost: 4,
    mods: { block: 0.05, defense: 0.03 }, effect: '+5% shield block, +3% defense.',
    note: 'Front-rank shield bearers covered the archers behind them.',
  },
  {
    id: 'ten-thousand', name: 'One of the Ten Thousand', culture: C, kind: 'perk', slot: 'perk', tier: 3, cost: 5,
    mods: { power: 0.1, staminaMax: 10 }, effect: '+10% damage, +10 max stamina.',
    note: 'Herodotus says the unit was kept at exactly ten thousand: a fallen man was replaced at once. Hence “Immortals”.',
  },
];
