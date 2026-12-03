/**
 * Fraction of a blow's damage stopped when it lands on the armored area.
 *
 * The ordering is grounded (cuts do poorly against mail and very poorly
 * against plate; blunt force and thrusts into gaps are the classic answers),
 * but the exact numbers are game tuning, not measurements.
 */
export const MATERIALS = {
  padded: { name: 'Padded cloth', cut: 0.4, thrust: 0.3, blunt: 0.35 },
  mail: { name: 'Mail', cut: 0.75, thrust: 0.4, blunt: 0.3 },
  lamellar: { name: 'Lamellar', cut: 0.7, thrust: 0.5, blunt: 0.35 },
  plate: { name: 'Plate', cut: 0.9, thrust: 0.8, blunt: 0.4 },
};
