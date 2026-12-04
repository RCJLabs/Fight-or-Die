import { AGOJIE_ITEMS } from './agojie.js';
import { AKALI_ITEMS } from './akali.js';
import { APACHE_ITEMS } from './apache.js';
import { AZTEC_ITEMS } from './aztec.js';
import { CELT_ITEMS } from './celt.js';
import { COMANCHE_ITEMS } from './comanche.js';
import { CONQUISTADOR_ITEMS } from './conquistador.js';
import { EGYPTIAN_ITEMS } from './egyptian.js';
import { ETHIOPIAN_ITEMS } from './ethiopian.js';
import { GLADIATOR_ITEMS } from './gladiator.js';
import { HAUDENOSAUNEE_ITEMS } from './haudenosaunee.js';
import { HAWAIIAN_ITEMS } from './hawaiian.js';
import { HIGHLANDER_ITEMS } from './highlander.js';
import { HUSSITE_ITEMS } from './hussite.js';
import { INCA_ITEMS } from './inca.js';
import { JANISSARY_ITEMS } from './janissary.js';
import { JOSEON_ITEMS } from './joseon.js';
import { KNIGHT_ITEMS } from './knight.js';
import { LANDSKNECHT_ITEMS } from './landsknecht.js';
import { MAMLUK_ITEMS } from './mamluk.js';
import { MAORI_ITEMS } from './maori.js';
import { MING_ITEMS } from './ming.js';
import { MONGOL_ITEMS } from './mongol.js';
import { MORO_ITEMS } from './moro.js';
import { PERSIAN_ITEMS } from './persian.js';
import { RAJPUT_ITEMS } from './rajput.js';
import { RELIC_ITEMS } from './relics.js';
import { ROMAN_ITEMS } from './roman.js';
import { SAMURAI_ITEMS } from './samurai.js';
import { SHAOLIN_ITEMS } from './shaolin.js';
import { SPARTAN_ITEMS } from './spartan.js';
import { TLINGIT_ITEMS } from './tlingit.js';
import { VARANGIAN_ITEMS } from './varangian.js';
import { VIKING_ITEMS } from './viking.js';
import { ZULU_ITEMS } from './zulu.js';

export const ALL_ITEMS = [
  ...SAMURAI_ITEMS,
  ...KNIGHT_ITEMS,
  ...VIKING_ITEMS,
  ...ROMAN_ITEMS,
  ...SPARTAN_ITEMS,
  ...AZTEC_ITEMS,
  ...MONGOL_ITEMS,
  ...ZULU_ITEMS,
  ...CELT_ITEMS,
  ...JANISSARY_ITEMS,
  ...RAJPUT_ITEMS,
  ...MING_ITEMS,
  ...EGYPTIAN_ITEMS,
  ...PERSIAN_ITEMS,
  ...MAMLUK_ITEMS,
  ...LANDSKNECHT_ITEMS,
  ...GLADIATOR_ITEMS,
  ...HUSSITE_ITEMS,
  ...MAORI_ITEMS,
  ...COMANCHE_ITEMS,
  ...INCA_ITEMS,
  ...APACHE_ITEMS,
  ...VARANGIAN_ITEMS,
  ...SHAOLIN_ITEMS,
  ...CONQUISTADOR_ITEMS,
  ...MORO_ITEMS,
  ...ETHIOPIAN_ITEMS,
  ...JOSEON_ITEMS,
  ...AGOJIE_ITEMS,
  ...AKALI_ITEMS,
  ...TLINGIT_ITEMS,
  ...HAWAIIAN_ITEMS,
  ...HIGHLANDER_ITEMS,
  ...HAUDENOSAUNEE_ITEMS,
  ...RELIC_ITEMS,
];
export const ITEMS = Object.fromEntries(ALL_ITEMS.map((i) => [i.id, i]));

export const RELIC_IDS = RELIC_ITEMS.map((r) => r.id);

/** A culture's market pool. Relics have their own culture, 'relic'. */
export function itemsForCulture(culture) {
  return ALL_ITEMS.filter((i) => i.culture === culture);
}
