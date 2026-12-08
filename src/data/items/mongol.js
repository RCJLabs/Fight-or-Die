/**
 * Mongol item pool, c. 1206–1368. Field meanings are documented in samurai.js.
 *
 * Mongol armies were mounted. The game fights on foot, so the kit is a horse
 * archer's gear used dismounted; the bow stays the centre of it.
 */
const C = 'mongol';

export const MONGOL_ITEMS = [
  // ── Ranged ──────────────────────────────────────────────
  {
    id: 'mongol-bow', name: 'Composite bow', culture: C, kind: 'weapon', slot: 'ranged', tier: 1, cost: 4,
    hands: 2, weight: 1.3, bands: { far: 1, reach: 0.5 },
    attacks: [{ type: 'thrust', power: 23 }], accuracy: 0.56, speed: 6, stamina: 6, ammo: 12, reload: 0,
    note: 'Recurve bow of horn, wood and sinew. Plano Carpini, who visited in 1246, says each man carried two or three bows and three quivers.',
  },
  {
    id: 'mongol-heavy-bow', name: 'War bow & heavy arrows', culture: C, kind: 'weapon', slot: 'ranged', tier: 3, cost: 6,
    hands: 2, weight: 1.6, bands: { far: 1, reach: 0.6 },
    attacks: [{ type: 'thrust', power: 29 }], accuracy: 0.58, speed: 5, stamina: 8, ammo: 8, reload: 0,
    penetration: 0.25,
    bleed: 1.5,
    note: 'Heavier draw and broad or bodkin heads for shooting at armored men up close. Mongol arrowheads came in many specialized shapes.',
  },

  // ── Polearm ─────────────────────────────────────────────
  {
    id: 'mongol-lance', name: 'Hooked lance', culture: C, kind: 'weapon', slot: 'long', tier: 2, cost: 4,
    hands: 2, weight: 2.5, bands: { reach: 1, close: 0.4 },
    attacks: [{ type: 'thrust', power: 22 }], accuracy: 0.7, speed: 7, stamina: 7, gapFinding: 0.05,
    note: 'Heavier cavalry carried lances, some with a hook below the head for pulling a rider from the saddle. On foot it is a spear.',
  },

  // ── Main weapons ────────────────────────────────────────
  {
    id: 'mongol-saber', name: 'Saber', culture: C, kind: 'weapon', slot: 'main', tier: 1, cost: 3,
    hands: 1, weight: 1.1, bands: { reach: 0.2, close: 1, grapple: 0.3 },
    attacks: [{ type: 'cut', power: 25 }, { type: 'thrust', power: 15 }], accuracy: 0.76, speed: 8, stamina: 6,
    penetration: 0.1,
    note: 'Lightly curved single-edged blade, the steppe cavalry sword. Straight swords were also carried.',
  },
  {
    id: 'mongol-mace', name: 'Flanged mace', culture: C, kind: 'weapon', slot: 'main', tier: 2, cost: 4,
    hands: 1, weight: 1.4, bands: { reach: 0.1, close: 1, grapple: 0.3 },
    attacks: [{ type: 'blunt', power: 27 }], accuracy: 0.73, speed: 7, stamina: 7,
    sunder: 0.12,
    note: 'Maces and axes were common sidearms in Mongol armies, and the answer to an armored opponent.',
  },

  // ── Dagger ──────────────────────────────────────────────
  {
    id: 'mongol-knife', name: 'Knife', culture: C, kind: 'weapon', slot: 'dagger', tier: 1, cost: 2,
    hands: 1, weight: 0.3, bands: { close: 0.3, grapple: 1 },
    attacks: [{ type: 'thrust', power: 15 }, { type: 'cut', power: 12 }], accuracy: 0.8, speed: 9, stamina: 4,
    gapFinding: 0.1,
    note: 'Everyday knife carried on the belt with a sharpening stone.',
  },

  // ── Shield ──────────────────────────────────────────────
  {
    id: 'mongol-shield', name: 'Wicker shield', culture: C, kind: 'shield', slot: 'shield', tier: 1, cost: 2,
    block: 0.12, weight: 2,
    note: 'Small round shield of wicker or leather. Plano Carpini mentions them, though archers often went without.',
  },

  // ── Armor ───────────────────────────────────────────────
  {
    id: 'deel', name: 'Quilted deel', culture: C, kind: 'armor', slot: 'torso', tier: 1, cost: 2,
    material: 'padded', coverage: 0.85, weight: 3,
    note: 'Thick padded coat. The story that silk undershirts let arrows be drawn out cleanly is often repeated; the evidence is thin.',
  },
  {
    id: 'leather-lamellar', name: 'Leather lamellar', culture: C, kind: 'armor', slot: 'torso', tier: 2, cost: 3,
    material: 'lamellar', coverage: 0.85, weight: 5.5,
    rank: 0.01,
    note: 'Lacquered strips of hardened hide laced together, described by Plano Carpini. The game treats it as lamellar, a little generously.',
  },
  {
    id: 'iron-lamellar', name: 'Iron lamellar', culture: C, kind: 'armor', slot: 'torso', tier: 3, cost: 5,
    material: 'lamellar', coverage: 0.9, weight: 9,
    fitted: 0.5,
    note: 'Iron plates laced in rows, for the heavy cavalry and the guard. Laced plates move with the body.',
  },
  {
    id: 'mongol-helm', name: 'Iron helmet', culture: C, kind: 'armor', slot: 'head', tier: 1, cost: 3,
    material: 'plate', coverage: 0.7, weight: 2,
    note: 'Tall conical helmet with a neck guard of leather or mail.',
  },
  {
    id: 'mongol-arm-guards', name: 'Lamellar arm guards', culture: C, kind: 'armor', slot: 'arms', tier: 2, cost: 3,
    material: 'lamellar', coverage: 0.65, weight: 1.5,
    note: 'Shoulder and upper-arm pieces of the same lamellar as the coat.',
  },

  // ── Training ────────────────────────────────────────────
  {
    id: 'nerge', name: 'The great hunt', culture: C, kind: 'perk', slot: 'perk', tier: 1, cost: 3,
    mods: { rangedAccuracy: 0.1 }, effect: '+10% ranged accuracy.',
    note: 'The nerge: huge ring hunts that drilled whole armies in shooting and moving on signal.',
  },
  {
    id: 'feigned-retreat', name: 'Feigned retreat', culture: C, kind: 'perk', slot: 'perk', tier: 2, cost: 4,
    mods: { mobility: 0.05, rangedAccuracy: 0.04 }, effect: 'Better footwork (+2% dodge), +4% ranged accuracy.',
    note: 'Falling back to draw an enemy out of formation, then turning on them. On foot it becomes footwork.',
  },
  {
    id: 'keshig', name: 'Keshig guardsman', culture: C, kind: 'perk', slot: 'perk', tier: 3, cost: 5,
    mods: { accuracy: 0.05, staminaMax: 10 }, effect: '+5% accuracy, +10 max stamina.',
    note: 'The khan’s guard, drawn from the sons of commanders and trained as the army’s elite.',
  },
  {
    id: 'steppe-pony', name: 'Steppe pony', culture: C, kind: 'perk', slot: 'perk', tier: 2, cost: 4, mount: 'steppe-pony',
    effect: 'Opens mounted, harder to hit with missiles; shoots, then charges on the third tick. The charge lands surer and harder and can knock them down.',
    note: 'Small, hardy and tireless; a Mongol rode with several, changing as each tired.',
  },
];
