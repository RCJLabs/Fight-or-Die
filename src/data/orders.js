/**
 * Battle orders: what you tell your fighter's people to do before a fight,
 * after Battlegrounds' tavern spells. Each round you may issue one, for
 * gold. It holds for the next fight only; changing it refunds the old one.
 * Rival bots issue them too (src/engine/bot.js).
 *
 *   mods    added to your fighter for that fight, like a relic's
 *   foe     added to your opponent's fighter
 *   band    the fight opens at this range (0 long range ... 3 clinch)
 *   field   the fight is on this battlefield, whatever was drawn
 *   needs   'ranged': only with a ranged weapon
 *   bot     when smart bots issue it (src/engine/bot.js): { mine, foe },
 *           each 'ranged', 'melee' or 'any': their own build (a ranged
 *           weapon or not) and the opponent's (the build it last fought
 *           with). null: never, as bots don't know the battlefield ahead.
 *   log     how the fight log puts it ("Your Viking … laid an ambush.")
 */
import { CLOSE } from './constants.js';

export const ORDERS = {
  ambush: {
    id: 'ambush',
    name: 'Ambush',
    cost: 3,
    band: CLOSE,
    bot: { mine: 'melee', foe: 'ranged' },
    effect: 'The fight opens at sword range: no volleys, no spear work at a distance.',
    log: 'lies in ambush: the fight opens at sword range',
    note: 'In AD 9 Arminius led three Roman legions under Varus into the forests and bogs of Germania and attacked them on the march. The legions were destroyed over several days.',
  },
  'night-raid': {
    id: 'night-raid',
    name: 'Night raid',
    cost: 3,
    foe: { staminaMax: -20, accuracy: -0.02 },
    bot: { mine: 'any', foe: 'any' },
    effect: 'Raid their camp the night before: they fight with 20 less max stamina and 2% less accuracy.',
    log: 'raided their camp in the night: they fight short of sleep',
    note: 'In June 1462 Vlad III of Wallachia attacked the camp of Mehmed II’s much larger army at night near Târgoviște. The raid failed to kill the sultan but threw the camp into confusion.',
  },
  'battle-fury': {
    id: 'battle-fury',
    name: 'Battle fury',
    cost: 2,
    mods: { power: 0.1, defense: -0.04 },
    bot: { mine: 'any', foe: 'melee' },
    effect: '+10% damage, −4% defense.',
    log: 'works up a battle fury',
    note: 'Polybius says the Gaesatae fought naked in the front ranks at Telamon in 225 BC. Norse sagas tell of berserkers who fought in a frenzy.',
  },
  stakes: {
    id: 'stakes',
    name: 'Stakes',
    cost: 2,
    mods: { rangedAccuracy: 0.06 },
    needs: 'ranged',
    bot: { mine: 'ranged', foe: 'any' },
    effect: 'You shoot from behind sharpened stakes, steady and unhurried: +6% ranged accuracy.',
    log: 'shoots from behind a row of sharpened stakes',
    note: 'Before Agincourt in 1415, Henry V had each archer cut a sharpened stake to plant in front of him against the French horse, according to the Gesta Henrici Quinti. The game lets the stakes steady any missile troops.',
  },
  scouts: {
    id: 'scouts',
    name: 'Scouts',
    cost: 2,
    mods: { accuracy: 0.03 },
    bot: { mine: 'any', foe: 'any' },
    effect: 'Scouts learn how they fight: +3% accuracy.',
    log: 'sent scouts ahead and knows how they fight',
    note: 'Mongol armies moved behind a screen of scouts that ranged far ahead and to the flanks, and they gathered news of a country before they invaded it.',
  },
  'choose-ground': {
    id: 'choose-ground',
    name: 'Choose the ground',
    cost: 1,
    field: 'open-field',
    bot: null,
    effect: 'The fight is on open field, whatever the battlefield.',
    log: 'chose the ground: the fight is on open field',
    note: 'Commanders refused battle on ground that suited the enemy and marched on until they found ground that suited them. Vegetius made the choice of ground one of a general’s first cares.',
  },
};

export const ORDER_IDS = Object.keys(ORDERS);
