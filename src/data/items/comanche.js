/**
 * Comanche item pool, c. 1750–1875. Field meanings are documented in samurai.js.
 *
 * The Comanche were among the finest horsemen anywhere and dominated the
 * southern plains for over a century. They fought mounted; the game puts
 * them on foot.
 */
const C = 'comanche';

export const COMANCHE_ITEMS = [
  // ── Ranged ──────────────────────────────────────────────
  {
    id: 'comanche-bow', name: 'Short bow', culture: C, kind: 'weapon', slot: 'ranged', tier: 1, cost: 4,
    hands: 2, weight: 1, bands: { far: 1, reach: 0.5 },
    attacks: [{ type: 'thrust', power: 20 }], accuracy: 0.56, speed: 7, stamina: 5, ammo: 12, reload: 0,
    note: 'Short sinew-backed bow made for shooting from horseback. Observers said a rider could loose arrows faster than a soldier could reload.',
  },
  {
    id: 'comanche-rifle', name: 'Trade rifle', culture: C, kind: 'weapon', slot: 'ranged', tier: 3, cost: 6,
    hands: 2, weight: 4.5, bands: { far: 1, reach: 0.6 },
    attacks: [{ type: 'thrust', power: 40 }], accuracy: 0.53, speed: 3, stamina: 3,
    ammo: 5, reload: 1, misfire: 0.1, penetration: 0.4,
    knockdown: 0.8,
    note: 'Guns came by trade, most of them light smoothbore flintlocks, quicker to load than the older matchlocks. Many warriors still preferred the bow for its rate of fire until repeating rifles arrived.',
  },

  // ── Polearm ─────────────────────────────────────────────
  {
    id: 'comanche-lance', name: 'Lance', culture: C, kind: 'weapon', slot: 'long', tier: 1, cost: 3,
    hands: 2, weight: 2.5, bands: { reach: 1, close: 0.4 },
    attacks: [{ type: 'thrust', power: 22 }], accuracy: 0.7, speed: 7, stamina: 7,
    note: 'Long lance, often with a steel blade from a trade sword. Carrying one was a mark of courage.',
  },

  // ── Main weapons ────────────────────────────────────────
  {
    id: 'comanche-club', name: 'War club', culture: C, kind: 'weapon', slot: 'main', tier: 1, cost: 3,
    hands: 1, weight: 1.1, bands: { reach: 0.1, close: 1, grapple: 0.4 },
    attacks: [{ type: 'blunt', power: 25 }], accuracy: 0.74, speed: 8, stamina: 6,
    note: 'Stone head bound to a wooden handle with rawhide.',
  },
  {
    id: 'comanche-tomahawk', name: 'Tomahawk', culture: C, kind: 'weapon', slot: 'main', tier: 2, cost: 4,
    hands: 1, weight: 0.9, bands: { reach: 0.15, close: 1, grapple: 0.4 },
    attacks: [{ type: 'cut', power: 27 }, { type: 'blunt', power: 18 }], accuracy: 0.76, speed: 9, stamina: 5,
    sunder: 0.25,
    note: 'Light trade axe with an iron head, also a tool.',
  },

  // ── Dagger ──────────────────────────────────────────────
  {
    id: 'comanche-knife', name: 'Butcher knife', culture: C, kind: 'weapon', slot: 'dagger', tier: 1, cost: 2,
    hands: 1, weight: 0.3, bands: { close: 0.3, grapple: 1 },
    attacks: [{ type: 'thrust', power: 16 }, { type: 'cut', power: 14 }], accuracy: 0.8, speed: 9, stamina: 4,
    gapFinding: 0.1,
    note: 'Steel trade knife in a beaded sheath.',
  },

  // ── Shield ──────────────────────────────────────────────
  {
    id: 'buffalo-shield', name: 'Buffalo-hide shield', culture: C, kind: 'shield', slot: 'shield', tier: 1, cost: 3,
    block: 0.18, weight: 3,
    note: 'Hide from a bull’s neck, shrunk hard over fire. It could turn arrows and sometimes a musket ball. Its painted cover carried the owner’s medicine.',
  },

  // ── Armor ───────────────────────────────────────────────
  {
    id: 'comanche-shirt', name: 'Hide shirt', culture: C, kind: 'armor', slot: 'torso', tier: 1, cost: 1,
    material: 'padded', coverage: 0.7, weight: 1.5,
    note: 'Buckskin shirt. Calling it armor is a liberty; many fought bare-chested.',
  },

  // ── Training ────────────────────────────────────────────
  {
    id: 'horse-archery', name: 'Horseback archery', culture: C, kind: 'perk', slot: 'perk', tier: 1, cost: 3,
    mods: { rangedAccuracy: 0.08 }, effect: '+8% ranged accuracy.',
    note: 'Boys rode from early childhood and practised shooting at a gallop.',
  },
  {
    id: 'counting-coup', name: 'Counting coup', culture: C, kind: 'perk', slot: 'perk', tier: 2, cost: 4,
    mods: { accuracy: 0.03, power: 0.05 }, effect: '+3% accuracy, +5% damage.',
    note: 'Touching a live enemy was among the highest honors on the plains, above killing at a distance.',
  },
  {
    id: 'raid-leader', name: 'Raid leader', culture: C, kind: 'perk', slot: 'perk', tier: 3, cost: 5,
    mods: { power: 0.08, defense: 0.04, staminaMax: 5 }, effect: '+8% damage, +4% defense, +5 max stamina.',
    note: 'War leaders led by reputation; men followed a raid by choice.',
  },
  {
    id: 'mustang', name: 'War pony', culture: C, kind: 'perk', slot: 'perk', tier: 2, cost: 4, mount: 'mustang',
    effect: 'Opens mounted, harder to hit with missiles; shoots, then charges on the third tick. The charge lands surer and harder and can knock them down.',
    note: 'Comanche riders were the finest on the plains, shooting from under the horse’s neck at a gallop.',
  },
];
