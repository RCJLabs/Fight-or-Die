/**
 * Celtic (Gaulish) item pool, c. 400–50 BC. Field meanings are documented in samurai.js.
 *
 * Most of what we know comes from Greek and Roman writers, who were enemies,
 * and from grave goods. Notes say which is which.
 */
const C = 'celt';

export const CELT_ITEMS = [
  // ── Ranged ──────────────────────────────────────────────
  {
    id: 'gaesum', name: 'Gaesum javelins', culture: C, kind: 'weapon', slot: 'ranged', tier: 1, cost: 3,
    hands: 1, weight: 2, bands: { far: 0.8, reach: 1 },
    attacks: [{ type: 'thrust', power: 26 }], accuracy: 0.57, speed: 6, stamina: 6, ammo: 3, reload: 0,
    penetration: 0.1,
    note: 'Heavy iron javelin. Greek and Roman writers name it as a typical Gaulish weapon.',
  },
  {
    id: 'celt-sling', name: 'Sling', culture: C, kind: 'weapon', slot: 'ranged', tier: 2, cost: 3,
    hands: 2, weight: 0.4, bands: { far: 1, reach: 0.3 },
    attacks: [{ type: 'blunt', power: 19 }], accuracy: 0.5, speed: 6, stamina: 5, ammo: 12, reload: 0,
    knockdown: 0.18,
    note: 'Iron Age hillforts such as Maiden Castle in Britain held stockpiles of tens of thousands of sling stones.',
  },

  // ── Polearm ─────────────────────────────────────────────
  {
    id: 'celt-spear', name: 'Broad spear', culture: C, kind: 'weapon', slot: 'long', tier: 1, cost: 3,
    hands: 1, weight: 2, bands: { reach: 1, close: 0.5 },
    attacks: [{ type: 'thrust', power: 20 }, { type: 'cut', power: 15 }], accuracy: 0.71, speed: 8, stamina: 6,
    note: 'The most common weapon in graves. Heads were often long and broad, some with wavy edges.',
  },

  // ── Main weapons ────────────────────────────────────────
  {
    id: 'la-tene-sword', name: 'La Tène longsword', culture: C, kind: 'weapon', slot: 'main', tier: 1, cost: 4,
    hands: 1, weight: 1.3, bands: { reach: 0.3, close: 1, grapple: 0.2 },
    attacks: [{ type: 'cut', power: 29 }, { type: 'thrust', power: 10 }], accuracy: 0.72, speed: 7, stamina: 8,
    note: 'Long slashing sword. Polybius says Gaulish swords bent and had to be straightened underfoot; many surviving blades are well made.',
  },
  {
    id: 'champion-sword', name: 'Champion’s sword', culture: C, kind: 'weapon', slot: 'main', tier: 3, cost: 6,
    hands: 1, weight: 1.4, bands: { reach: 0.35, close: 1, grapple: 0.2 },
    attacks: [{ type: 'cut', power: 33 }, { type: 'thrust', power: 13 }], accuracy: 0.75, speed: 7, stamina: 8,
    parry: 0.12,
    note: 'The best La Tène blades were carefully forged, with decorated bronze scabbards. A noble’s weapon. The game lets a well-forged blade parry better.',
  },

  // ── Dagger ──────────────────────────────────────────────
  {
    id: 'celt-dagger', name: 'Hilted dagger', culture: C, kind: 'weapon', slot: 'dagger', tier: 1, cost: 2,
    hands: 1, weight: 0.4, bands: { close: 0.3, grapple: 1 },
    attacks: [{ type: 'thrust', power: 16 }, { type: 'cut', power: 12 }], accuracy: 0.79, speed: 9, stamina: 4,
    gapFinding: 0.1,
    note: 'Some Celtic daggers have hilts shaped like a little human figure.',
  },

  // ── Shield ──────────────────────────────────────────────
  {
    id: 'celt-shield', name: 'Oval shield', culture: C, kind: 'shield', slot: 'shield', tier: 1, cost: 3,
    block: 0.21, weight: 4.5,
    note: 'Tall oval or long six-sided wooden shield with a central spine and iron boss.',
  },

  // ── Armor ───────────────────────────────────────────────
  {
    id: 'celt-mail', name: 'Mail shirt', culture: C, kind: 'armor', slot: 'torso', tier: 2, cost: 4,
    material: 'mail', coverage: 0.85, weight: 9,
    note: 'Mail was probably a Celtic invention; one of the oldest finds is from Ciumești in Romania, 3rd century BC. Costly, so worn by the elite. Varro says the Romans took mail from the Gauls, so the game gives it the lorica hamata’s coverage.',
  },
  {
    id: 'celt-helm', name: 'Bronze helmet', culture: C, kind: 'armor', slot: 'head', tier: 1, cost: 2,
    material: 'bronze', coverage: 0.65, weight: 1.5,
    note: 'Montefortino-type helmet, a Celtic design the Romans later adopted.',
  },

  // ── Training ────────────────────────────────────────────
  {
    id: 'champions-portion', name: 'Champion’s portion', culture: C, kind: 'perk', slot: 'perk', tier: 1, cost: 3,
    mods: { accuracy: 0.05 }, effect: '+5% accuracy.',
    note: 'Posidonius says the bravest man at a feast claimed the best cut of meat, and that the claim was settled by fighting.',
  },
  {
    id: 'single-combat', name: 'Single combat', culture: C, kind: 'perk', slot: 'perk', tier: 2, cost: 4,
    mods: { power: 0.13 }, effect: '+13% damage.',
    note: 'Roman writers describe Gaulish champions stepping out before a battle to challenge any comer.',
  },
  {
    id: 'gaesatae', name: 'Gaesatae', culture: C, kind: 'perk', slot: 'perk', tier: 3, cost: 5,
    mods: { power: 0.15, mobility: 0.05, defense: -0.02 }, effect: '+15% damage, better footwork (+2% dodge), −2% defense.',
    note: 'Polybius says the Gaesatae fought naked in the front rank at Telamon, 225 BC. He was writing about an enemy.',
  },
];
