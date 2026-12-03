import { SAMURAI_ITEMS } from './samurai.js';
import { KNIGHT_ITEMS } from './knight.js';

export const ALL_ITEMS = [...SAMURAI_ITEMS, ...KNIGHT_ITEMS];
export const ITEMS = Object.fromEntries(ALL_ITEMS.map((i) => [i.id, i]));

export function itemsForCulture(culture) {
  return ALL_ITEMS.filter((i) => i.culture === culture);
}
