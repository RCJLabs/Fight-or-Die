/**
 * Battle supplies: bought in the shop for the next fight only, like a
 * battle order, but carried rather than commanded. Up to SUPPLY_RULES.max
 * of them, each once; the fight spends them (Run.recordResult), and one
 * dropped before the fight is refunded in full.
 *
 *   mods   added to your fighter for that fight, like a relic's
 *   needs  'ranged' | 'shield' | 'armor': only bought with one (sold
 *          afterwards, the supply stays and does nothing)
 *   arena  weather gear: only bought when the round is fought on that
 *          battlefield (data/arenas.js), and it works only there
 *   misfire  added to every firearm's misfire chance (never below 0)
 */

export const SUPPLY_RULES = {
  /** Supplies carried into one fight. */
  max: 2,
};

export const SUPPLIES = {
  whetstone: {
    id: 'whetstone',
    name: 'Whetstone',
    cost: 1,
    mods: { power: 0.04 },
    effect: 'Edges honed the night before: +4% damage.',
    note: 'Whetstones are common finds in early medieval graves across northern Europe, often worn at the belt. A dulled edge cuts cloth and leather badly.',
  },
  'spare-quiver': {
    id: 'spare-quiver',
    name: 'Spare quiver',
    cost: 1,
    needs: 'ranged',
    mods: { ammo: 2, rangedAccuracy: 0.06 },
    effect: 'The pick of the arrows, and more of them: 2 more shots for every ranged weapon, +6% ranged accuracy.',
    note: 'John of Plano Carpini, at the Mongol court in 1245–47, wrote that each Mongol warrior carried two or three bows and three large quivers full of arrows.',
  },
  'rawhide-rim': {
    id: 'rawhide-rim',
    name: 'Rawhide rim',
    cost: 1,
    needs: 'shield',
    mods: { block: 0.04 },
    effect: 'The shield’s edge bound fresh: +4% block.',
    note: 'Many early medieval shields were edged with rawhide, sewn on wet; it shrinks hard as it dries and holds the boards together under blows. A rim rebound before one fight is the game’s shorthand for that care.',
  },
  'armor-laces': {
    id: 'armor-laces',
    name: 'Laced and checked',
    cost: 1,
    needs: 'armor',
    mods: { coverage: 0.1 },
    effect: 'Every lace and buckle checked: +10% coverage on each armor piece.',
    note: 'Mail and plate were tied to the body and to each other with laces called points. Armor that sat badly left gaps, which is one reason a man was armed by a helper before a fight.',
  },
  'hot-meal': {
    id: 'hot-meal',
    name: 'Hot meal',
    cost: 1,
    mods: { accuracy: 0.02, staminaMax: 10 },
    effect: 'Fed and warm before the fight, with steadier hands: +2% accuracy, +10 max stamina.',
    note: 'Before the Trebia in December 218 BC Hannibal had his men eat and warm themselves by their fires, then drew the Romans across the icy river before they had eaten. Polybius puts the Roman defeat partly down to hunger and cold.',
  },
  'oilcloth': {
    id: 'oilcloth',
    name: 'Oilcloth and wax',
    cost: 1,
    needs: 'ranged',
    arena: 'rain',
    misfire: -0.15,
    mods: { rangedAccuracy: 0.05 },
    effect: 'In the rain only: bowstrings waxed, gunlocks wrapped: +5% ranged accuracy, firearms misfire 15% less often.',
    note: 'Bowstrings were rubbed with beeswax against the wet, and matchlock men carried covers for their locks. Some accounts of Crécy (1346) say a shower before the battle slackened the Genoese crossbowmen’s strings while the English kept theirs dry; historians doubt how much it decided.',
  },
  hobnails: {
    id: 'hobnails',
    name: 'Hobnailed boots',
    cost: 1,
    arena: 'mud',
    mods: { weightPenalty: -0.15, mobility: 0.03 },
    effect: 'In the mud only: iron hobnails grip the ground: carried weight costs 15% less, +3% footwork.',
    note: 'Roman soldiers’ caligae were studded with iron hobnails for grip. Josephus tells of the centurion Julianus, who in AD 70 slipped on the Temple’s stone pavement in his nailed boots and was killed where he fell.',
  },
  waterskins: {
    id: 'waterskins',
    name: 'Full waterskins',
    cost: 1,
    arena: 'heat',
    mods: { staminaMax: 15, weightPenalty: -0.15 },
    effect: 'In the desert heat only: water to spare: +15 max stamina, carried weight costs 15% less.',
    note: 'At Hattin in July 1187 Saladin kept the crusader army from the water on a hot, dry march; thirsty and choked by the smoke of fires his men set, it was destroyed.',
  },
};

export const SUPPLY_IDS = Object.keys(SUPPLIES);
