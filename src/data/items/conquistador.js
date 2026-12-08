/**
 * Conquistador item pool, c. 1492–1572. Field meanings are documented in samurai.js.
 *
 * The Spanish soldiers of fortune who brought down the Aztec and Inca
 * empires, with steel, horses, guns and, above all, tens of thousands of
 * native allies. The game takes the man on foot.
 */
const C = 'conquistador';

export const CONQUISTADOR_ITEMS = [
  // ── Ranged ──────────────────────────────────────────────
  {
    id: 'ballesta', name: 'Crossbow', culture: C, kind: 'weapon', slot: 'ranged', tier: 1, cost: 4,
    hands: 2, weight: 4, bands: { far: 1, reach: 0.5 },
    attacks: [{ type: 'thrust', power: 32 }], accuracy: 0.6, speed: 3, stamina: 4, ammo: 8, reload: 1,
    penetration: 0.25,
    note: 'Crossbowmen marched with Cortés in 1519, beside a smaller number of arquebusiers.',
  },
  {
    id: 'conq-arquebus', name: 'Arquebus', culture: C, kind: 'weapon', slot: 'ranged', tier: 3, cost: 7,
    hands: 2, weight: 5, bands: { far: 1, reach: 0.6 },
    attacks: [{ type: 'thrust', power: 44 }], accuracy: 0.54, speed: 3, stamina: 3,
    ammo: 6, reload: 2, misfire: 0.1, penetration: 0.5,
    knockdown: 0.8,
    note: 'Matchlock gun. Few came with the first expeditions; slow to load, and the powder had to be kept dry.',
  },

  // ── Polearms ────────────────────────────────────────────
  {
    id: 'conq-pike', name: 'Pike', culture: C, kind: 'weapon', slot: 'long', tier: 1, cost: 3,
    hands: 2, weight: 4, bands: { reach: 1, close: 0.3 },
    attacks: [{ type: 'thrust', power: 24 }], accuracy: 0.71, speed: 7, stamina: 7, gapFinding: 0.05,
    note: 'Long pike. Before facing Narváez’s horsemen in 1520, Cortés had pikes made by Chinantec allies, with copper heads.',
  },
  {
    id: 'conq-halberd', name: 'Halberd', culture: C, kind: 'weapon', slot: 'long', tier: 2, cost: 5,
    hands: 2, weight: 3, bands: { reach: 1, close: 0.8 },
    attacks: [{ type: 'cut', power: 32 }, { type: 'thrust', power: 20 }], accuracy: 0.7, speed: 6, stamina: 9,
    sunder: 0.18,
    note: 'Axe, spike and hook on a long haft. In Spanish companies the sergeant carried one.',
  },

  // ── Main weapons ────────────────────────────────────────
  {
    id: 'conq-sword', name: 'Sword', culture: C, kind: 'weapon', slot: 'main', tier: 1, cost: 3,
    hands: 1, weight: 1.2, bands: { reach: 0.25, close: 1, grapple: 0.3 },
    attacks: [{ type: 'cut', power: 24 }, { type: 'thrust', power: 20 }], accuracy: 0.77, speed: 8, stamina: 6,
    note: 'Cut-and-thrust sword. The espada ropera, a sword worn with everyday clothes, probably gave English the word “rapier”.',
  },
  {
    id: 'toledo-blade', name: 'Toledo blade', culture: C, kind: 'weapon', slot: 'main', tier: 2, cost: 5,
    hands: 1, weight: 1.2, bands: { reach: 0.3, close: 1, grapple: 0.3 },
    attacks: [{ type: 'cut', power: 27 }, { type: 'thrust', power: 23 }], accuracy: 0.78, speed: 8, stamina: 6,
    parry: 0.09,
    note: 'Toledo’s swordsmiths were famous across Europe by the 16th century.',
  },

  // ── Dagger ──────────────────────────────────────────────
  {
    id: 'conq-dagger', name: 'Dagger', culture: C, kind: 'weapon', slot: 'dagger', tier: 1, cost: 2,
    hands: 1, weight: 0.4, bands: { close: 0.3, grapple: 1 },
    attacks: [{ type: 'thrust', power: 17 }, { type: 'cut', power: 11 }], accuracy: 0.8, speed: 9, stamina: 4,
    gapFinding: 0.12,
    note: 'Long double-edged dagger worn at the belt.',
  },

  // ── Shields ─────────────────────────────────────────────
  {
    id: 'adarga', name: 'Adarga', culture: C, kind: 'shield', slot: 'shield', tier: 1, cost: 2,
    block: 0.14, weight: 2,
    note: 'Light heart-shaped shield of layered hide, taken over from the Moors of Granada. Mostly a horseman’s shield.',
  },
  {
    id: 'rodela', name: 'Rodela', culture: C, kind: 'shield', slot: 'shield', tier: 1, cost: 3,
    block: 0.17, weight: 4,
    note: 'Round shield, often of steel. Spain’s rodeleros, sword-and-shield men, fought among the pikes in Italy, and many of Cortés’s men fought the same way.',
  },

  // ── Armor ───────────────────────────────────────────────
  {
    id: 'escaupil', name: 'Escaupil', culture: C, kind: 'armor', slot: 'torso', tier: 1, cost: 2,
    material: 'padded', coverage: 0.88, weight: 3.5,
    note: 'Quilted cotton armor, copied from the Aztecs’ ichcahuipilli. Many Spaniards took to it: cooler than steel, and good against arrows and darts.',
  },
  {
    id: 'conq-mail', name: 'Mail shirt', culture: C, kind: 'armor', slot: 'torso', tier: 1, cost: 2,
    material: 'mail', coverage: 0.86, weight: 9,
    note: 'Mail shirt, worn by the better-off men. Heavy and hot in the tropics.',
  },
  {
    id: 'peto', name: 'Breastplate', culture: C, kind: 'armor', slot: 'torso', tier: 3, cost: 6,
    material: 'plate', coverage: 0.84, weight: 9,
    proof: true,
    note: 'Steel breastplate and backplate. Expensive, and rare among the rank and file. The best were proofed against shot.',
  },
  {
    id: 'morion', name: 'Morion', culture: C, kind: 'armor', slot: 'head', tier: 1, cost: 3,
    material: 'plate', coverage: 0.7, weight: 2,
    note: 'Crested steel helmet with an upturned brim. It came in around the middle of the century, after the conquests of Mexico and Peru; earlier men wore sallets and open helmets. The game uses the famous shape.',
  },

  // ── Training ────────────────────────────────────────────
  {
    id: 'rodelero-drill', name: 'Sword and shield', culture: C, kind: 'perk', slot: 'perk', tier: 1, cost: 3,
    mods: { block: 0.05, accuracy: 0.01 }, effect: '+5% shield block, +1% accuracy.',
    note: 'Machiavelli tells how Spanish sword-and-shield men got in under the German pikes at Ravenna in 1512.',
  },
  {
    id: 'long-march', name: 'The long march', culture: C, kind: 'perk', slot: 'perk', tier: 2, cost: 4,
    mods: { staminaMax: 10, defense: 0.03 }, effect: '+10 max stamina, +3% defense.',
    note: 'Cortés’s men marched from the coast over the mountains to Tenochtitlan, and Pizarro’s climbed into the Andes.',
  },
  {
    id: 'santiago', name: 'Santiago!', culture: C, kind: 'perk', slot: 'perk', tier: 3, cost: 5,
    mods: { power: 0.12, staminaMax: 5 }, effect: '+12% damage, +5 max stamina.',
    note: 'The Spanish war cry called on Saint James, Spain’s patron saint. Some chroniclers told of the saint riding with them in battle.',
  },
  {
    id: 'jennet', name: 'Jennet', culture: C, kind: 'perk', slot: 'perk', tier: 2, cost: 5, mount: 'jennet',
    effect: 'Opens mounted; charges on the first tick, surer and likelier to knock down. The charge lands surer and harder and can knock them down.',
    note: 'Light Spanish horse ridden short-stirruped (a la jineta); in the Americas the horse alone was a weapon few foes had met.',
  },
];
