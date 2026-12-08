/**
 * Mamluk item pool, c. 1250–1517. Field meanings are documented in samurai.js.
 *
 * The Mamluks were slave-soldiers turned ruling class in Egypt and Syria,
 * trained from boyhood in furusiyya: horsemanship, archery, lance and sword.
 * They fought mounted; the game puts them on foot.
 */
const C = 'mamluk';

export const MAMLUK_ITEMS = [
  // ── Ranged ──────────────────────────────────────────────
  {
    id: 'mamluk-bow', name: 'Composite bow', culture: C, kind: 'weapon', slot: 'ranged', tier: 1, cost: 4,
    hands: 2, weight: 1.3, bands: { far: 1, reach: 0.5 },
    attacks: [{ type: 'thrust', power: 23 }], accuracy: 0.57, speed: 6, stamina: 6, ammo: 12, reload: 0,
    note: 'Furusiyya manuals drill archers to shoot fast and accurately; a trained Mamluk was expected to loose several arrows in a few seconds.',
  },

  // ── Polearm ─────────────────────────────────────────────
  {
    id: 'mamluk-lance', name: 'Lance', culture: C, kind: 'weapon', slot: 'long', tier: 2, cost: 4,
    hands: 2, weight: 2.5, bands: { reach: 1, close: 0.4 },
    attacks: [{ type: 'thrust', power: 23 }], accuracy: 0.7, speed: 7, stamina: 7, gapFinding: 0.05,
    note: 'Lance exercises, the birjas, filled whole chapters of the manuals. On foot it is a spear.',
  },

  // ── Main weapons ────────────────────────────────────────
  {
    id: 'mamluk-sword', name: 'Sword', culture: C, kind: 'weapon', slot: 'main', tier: 1, cost: 4,
    hands: 1, weight: 1.2, bands: { reach: 0.25, close: 1, grapple: 0.3 },
    attacks: [{ type: 'cut', power: 24 }, { type: 'thrust', power: 14 }], accuracy: 0.76, speed: 8, stamina: 6,
    note: 'Mostly straight or slightly curved blades; the deeply curved saber spread later.',
  },
  {
    id: 'dabbus', name: 'Dabbūs', culture: C, kind: 'weapon', slot: 'main', tier: 2, cost: 4,
    hands: 1, weight: 1.4, bands: { reach: 0.1, close: 1, grapple: 0.3 },
    attacks: [{ type: 'blunt', power: 29 }], accuracy: 0.73, speed: 7, stamina: 7,
    knockdown: 0.18,
    note: 'Flanged mace, carried at the saddle against armored opponents.',
  },
  {
    id: 'tabarzin', name: 'Ṭabarzīn', culture: C, kind: 'weapon', slot: 'main', tier: 3, cost: 6,
    hands: 1, weight: 1.4, bands: { reach: 0.2, close: 1, grapple: 0.3 },
    attacks: [{ type: 'cut', power: 32 }, { type: 'blunt', power: 22 }], accuracy: 0.76, speed: 7, stamina: 7,
    penetration: 0.2,
    sunder: 0.4,
    note: '“Saddle axe”: a light axe hung from the saddle. A guard unit, the tabardariyya, was named after it.',
  },

  // ── Dagger ──────────────────────────────────────────────
  {
    id: 'khanjar', name: 'Khanjar', culture: C, kind: 'weapon', slot: 'dagger', tier: 1, cost: 2,
    hands: 1, weight: 0.4, bands: { close: 0.3, grapple: 1 },
    attacks: [{ type: 'thrust', power: 16 }, { type: 'cut', power: 13 }], accuracy: 0.8, speed: 9, stamina: 4,
    gapFinding: 0.12,
    note: 'Curved double-edged dagger.',
  },

  // ── Shield ──────────────────────────────────────────────
  {
    id: 'turs', name: 'Turs', culture: C, kind: 'shield', slot: 'shield', tier: 1, cost: 3,
    block: 0.16, weight: 3,
    note: 'Round shield of wood, leather or cane, small enough to use on horseback.',
  },

  // ── Armor ───────────────────────────────────────────────
  {
    id: 'jubba', name: 'Quilted jubba', culture: C, kind: 'armor', slot: 'torso', tier: 1, cost: 2,
    material: 'padded', coverage: 0.85, weight: 3.5,
    note: 'Thick quilted coat, worn alone or under mail.',
  },
  {
    id: 'kazaghand', name: 'Kazaghand', culture: C, kind: 'armor', slot: 'torso', tier: 2, cost: 5,
    material: 'mail', coverage: 0.87, weight: 8.5,
    rank: 0.01,
    note: 'Mail hidden between layers of padded fabric, often faced with fine cloth. Crusader writers copied the idea.',
  },
  {
    id: 'jawshan', name: 'Jawshan', culture: C, kind: 'armor', slot: 'torso', tier: 3, cost: 6,
    material: 'lamellar', coverage: 0.87, weight: 9.5,
    fitted: 0.5,
    note: 'Lamellar cuirass of steel plates, the heavy option for elite horsemen. Laced plates move with the body.',
  },
  {
    id: 'mamluk-helm', name: 'Turban helmet', culture: C, kind: 'armor', slot: 'head', tier: 1, cost: 3,
    material: 'plate', coverage: 0.72, weight: 2.2,
    note: 'Tall fluted steel helmet, wide enough to wear over a turban, with a mail neck curtain.',
  },
  {
    id: 'mamluk-bazuband', name: 'Bāzūband', culture: C, kind: 'armor', slot: 'arms', tier: 2, cost: 3,
    material: 'plate', coverage: 0.65, weight: 1.5,
    note: 'Steel forearm guards.',
  },

  // ── Training ────────────────────────────────────────────
  {
    id: 'furusiyya', name: 'Furūsiyya', culture: C, kind: 'perk', slot: 'perk', tier: 1, cost: 3,
    mods: { accuracy: 0.04, rangedAccuracy: 0.04 }, effect: '+4% accuracy, +4% ranged accuracy.',
    note: 'The Mamluk martial curriculum, taught in barracks schools over years.',
  },
  {
    id: 'qabaq', name: 'Qabaq shooting', culture: C, kind: 'perk', slot: 'perk', tier: 2, cost: 4,
    mods: { rangedAccuracy: 0.08, mobility: 0.05 }, effect: '+8% ranged accuracy, better footwork (+2% dodge).',
    note: 'Shooting at a gourd on a tall pole while riding past, a test of skill and showmanship.',
  },
  {
    id: 'ayn-jalut', name: 'Ayn Jalut veteran', culture: C, kind: 'perk', slot: 'perk', tier: 3, cost: 5,
    mods: { power: 0.08, staminaMax: 10 }, effect: '+8% damage, +10 max stamina.',
    note: 'In 1260 the Mamluks beat a Mongol army at Ayn Jalut in Palestine, one of the Mongols’ first major defeats.',
  },
  {
    id: 'arab-horse', name: 'Arabian horse', culture: C, kind: 'perk', slot: 'perk', tier: 3, cost: 6, mount: 'arab-horse',
    effect: 'Opens mounted; charges on the first tick. The charge lands surer and harder and can knock them down.',
    note: 'Mamluks trained horse and rider together from boyhood (furusiyya); the lance exercises were a school of their own.',
  },
];
