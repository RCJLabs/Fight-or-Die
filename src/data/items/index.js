import { AZTEC_ITEMS } from './aztec.js';
import { KNIGHT_ITEMS } from './knight.js';
import { ROMAN_ITEMS } from './roman.js';
import { SAMURAI_ITEMS } from './samurai.js';
import { SPARTAN_ITEMS } from './spartan.js';
import { VIKING_ITEMS } from './viking.js';

export const ALL_ITEMS = [
  ...SAMURAI_ITEMS,
  ...KNIGHT_ITEMS,
  ...VIKING_ITEMS,
  ...ROMAN_ITEMS,
  ...SPARTAN_ITEMS,
  ...AZTEC_ITEMS,
];
export const ITEMS = Object.fromEntries(ALL_ITEMS.map((i) => [i.id, i]));

export function itemsForCulture(culture) {
  return ALL_ITEMS.filter((i) => i.culture === culture);
}
