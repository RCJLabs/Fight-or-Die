/**
 * Battlefields. From round 2, each round of a run is fought on one, drawn
 * from the run's seed (arenaFor in src/engine/arena.js), and the shop shows
 * it before you buy. Effects apply to both fighters alike:
 *
 *   mods          added to each fighter's mods, like a passive (keys as in
 *                 fighter.js: rangedAccuracy, weightPenalty, staminaMax...)
 *   misfire       added to every firearm's misfire chance
 *   slotAccuracy  added to the accuracy of the weapons in a slot
 *   startBand     the range the fight opens at (0 long range ... 3 clinch)
 *   bleed         how much faster wounds bleed (blood lost each tick, times)
 *   weight        how often it comes up, relative to the others; 0 for one
 *                 only a run mutator brings (data/mutators.js)
 *
 * Like items, each has a historical `note`.
 */
export const ARENAS = {
  'open-field': {
    id: 'open-field',
    name: 'Open field',
    desc: 'Firm, open ground. No special conditions.',
    weight: 3,
    note: 'Most pitched battles were fought on open ground that both sides were willing to accept.',
  },
  rain: {
    id: 'rain',
    name: 'Rain',
    desc: 'Firearms misfire much more often (+20%); −5% ranged accuracy.',
    weight: 1,
    misfire: 0.2,
    mods: { rangedAccuracy: -0.05 },
    note: 'Wet powder silenced matchlocks, and wet strings sapped bows and crossbows. Chroniclers blamed rain for the Genoese crossbowmen’s showing at Crécy (1346), though historians still argue it.',
  },
  mud: {
    id: 'mud',
    name: 'Mud',
    desc: 'Carried weight costs 40% more stamina and dodge; worse footwork (−2% dodge).',
    weight: 1,
    mods: { weightPenalty: 0.4, mobility: -0.05 },
    note: 'At Agincourt (1415) French men-at-arms crossed a ploughed, rain-soaked field and reached the English line exhausted.',
  },
  forest: {
    id: 'forest',
    name: 'Forest',
    desc: 'Trees break up long shots and long weapons: −7% ranged accuracy, −8% accuracy with polearms.',
    weight: 1,
    slotAccuracy: { long: -0.08 },
    mods: { rangedAccuracy: -0.07 },
    note: 'In the Teutoburg Forest (9 AD) Germanic warriors struck a strung-out Roman column at close quarters, where its order counted for little.',
  },
  night: {
    id: 'night',
    name: 'Night',
    desc: '−12% ranged accuracy, −2% accuracy.',
    weight: 1,
    mods: { rangedAccuracy: -0.12, accuracy: -0.02 },
    note: 'Night fighting was rare and risky. Vlad III’s night attack on the Ottoman camp at Târgoviște (1462) is a famous exception.',
  },
  heat: {
    id: 'heat',
    name: 'Desert heat',
    desc: '−15 max stamina; carried weight costs 30% more stamina and dodge.',
    weight: 1,
    mods: { staminaMax: -15, weightPenalty: 0.3 },
    note: 'At Hattin (1187) the crusader army, cut off from water in July heat, was worn down before the battle was decided.',
  },
  // Last, with no weight: only run mutators (data/mutators.js) bring
  // these, and the other arenas are drawn as before.
  volley: {
    id: 'volley',
    name: 'Missile duel',
    desc: 'Every ranged weapon carries 4 more shots; +5% ranged accuracy.',
    weight: 0,
    mods: { ammo: 4, rangedAccuracy: 0.05 },
    note: 'Many battles opened with an exchange of missiles, and some went no further: skirmishers kept their distance and emptied their quivers.',
  },
  'blood-moon': {
    id: 'blood-moon',
    name: 'Blood moon',
    desc: 'Wounds bleed three times as fast.',
    weight: 0,
    bleed: 3,
    note: 'The red moon of a total lunar eclipse. The Fourth Crusade’s chroniclers and many others read eclipses as omens; it makes no wound worse, which is the game’s liberty.',
  },
};

export const ARENA_IDS = Object.keys(ARENAS);
