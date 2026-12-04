/**
 * Fraction of a blow's damage stopped when it lands on the armored area.
 *
 * The ordering is grounded (cuts do poorly against mail and very poorly
 * against plate; blunt force and thrusts into gaps are the classic answers),
 * but the exact numbers are game tuning, not measurements.
 *
 * `metal`: obsidian and other brittle edges chip when they strike it.
 */
export const MATERIALS = {
  padded: { name: 'Padded textile', cut: 0.5, thrust: 0.4, blunt: 0.35, metal: false },
  mail: { name: 'Mail', cut: 0.75, thrust: 0.4, blunt: 0.3, metal: true },
  lamellar: { name: 'Lamellar', cut: 0.7, thrust: 0.5, blunt: 0.35, metal: true },
  bronze: { name: 'Bronze', cut: 0.8, thrust: 0.65, blunt: 0.35, metal: true },
  plate: { name: 'Plate', cut: 0.9, thrust: 0.8, blunt: 0.4, metal: true },
  // Slats and rods of hard wood laced with cord (Tlingit, Haudenosaunee).
  // Good against arrows and knives; a club's blow still carries through.
  wood: { name: 'Wood', cut: 0.65, thrust: 0.5, blunt: 0.25, metal: false },
};
