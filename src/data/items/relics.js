/**
 * Relics: rare items open to every warrior, like TFT's artifacts and
 * Battlegrounds' trinkets. They sit in their own slots (RULES.maxRelics),
 * show up in the market from tier 4, and can be discovered (a ★★★
 * masterwork, a champion's spoils).
 *
 *   mods   added to the fighter, like a technique's
 *   econ   run effects: interestMax (added to the cap), winGold (after a
 *          win), freeRerolls (free rerolls each round)
 */
const C = 'relic';
const relic = (r) => ({ culture: C, kind: 'relic', slot: 'relic', tier: 4, ...r });

export const RELIC_ITEMS = [
  relic({
    id: 'battle-standard', name: 'Battle standard', cost: 7,
    mods: { staminaMax: 15, defense: 0.04 }, effect: '+15 max stamina, +4% defense.',
    note: 'Armies fought under standards, and losing one was a disgrace: a Roman legion’s eagle, a medieval banner, a Mongol horsetail tug. Men rallied to them when a fight turned.',
  }),
  relic({
    id: 'wootz-steel', name: 'Wootz steel', cost: 8,
    mods: { power: 0.08 }, effect: '+8% damage.',
    note: 'Crucible steel from southern India and Sri Lanka, traded across the Islamic world and forged into “Damascus” blades with a watered pattern. The game lets it improve any weapon.',
  }),
  relic({
    id: 'reliquary', name: 'Reliquary', cost: 6,
    mods: { defense: 0.04 }, effect: '+4% defense.',
    note: 'Soldiers carried relics into battle for protection. At Antioch in 1098, starving crusaders dug up a lance said to have pierced Christ, marched out behind it and won.',
  }),
  relic({
    id: 'fight-book', name: 'Fight book', cost: 7,
    mods: { accuracy: 0.05 }, effect: '+5% accuracy.',
    note: 'Masters wrote their art down. The oldest surviving European fight book, the Tower Fechtbuch (I.33), dates from around 1300 and teaches sword and buckler.',
  }),
  relic({
    id: 'armorers-mark', name: 'Milanese mark', cost: 7,
    mods: { coverage: 0.08 }, effect: '+8% armor coverage everywhere.',
    note: 'Milan’s armorers, the Missaglia workshop among them, stamped their marks on harness sold across Europe. The game lets a master’s fitting improve any armor.',
  }),
  relic({
    id: 'three-quivers', name: 'Three quivers', cost: 6,
    mods: { ammo: 3, rangedAccuracy: 0.03 }, effect: '+3 ammunition, +3% ranged accuracy.',
    note: 'Plano Carpini, who visited the Mongols in the 1240s, says each man carried two or three bows and three large quivers full of arrows.',
  }),
  relic({
    id: 'war-chest', name: 'War chest', cost: 6,
    econ: { interestMax: 2 }, effect: 'Interest up to +5g a round instead of +3g.',
    note: 'Roman soldiers banked part of their pay with the standard-bearers. Vegetius says the savings kept men from deserting the standards they were kept under.',
  }),
  relic({
    id: 'plunder-rights', name: 'Plunder rights', cost: 6,
    econ: { winGold: 2 }, effect: '+2g after every win.',
    note: 'Booty paid many soldiers. English contracts of war in the 14th and 15th centuries gave a captain a third of his men’s winnings, and the king a third of the captain’s.',
  }),
  relic({
    id: 'quartermaster', name: 'Quartermaster', cost: 5,
    econ: { freeRerolls: 1 }, effect: 'Your first reroll each round is free.',
    note: 'Armies on campaign needed officers to find and hand out supplies. The Ottomans stocked depots along their marching routes, ahead of most European armies of the time.',
  }),
];
