/**
 * Horses, charge only (December 2026). Each warrior who fought mounted can
 * learn one as training (its item's `mount` names it here); `npm run sim --
 * horses` measures what each is worth on drafted builds.
 *
 * A rider opens the fight mounted, at long range or polearm range. Until
 * the horse's charge tick (`ticks`, known to both sides) they fight from
 * the saddle as on foot, and harder to hit with missiles. On it they
 * charge, or get down at no cost if a charge isn't worth what it gives up
 * (a horse archer's range). The charge covers the ground in one tick,
 * whatever the foe does: to polearm range with a polearm (a couched lance)
 * or sword range with a main weapon (a cut at the gallop). Its blow is
 * surer and harder, with a chance to knock them down. Then the rider
 * fights on foot.
 *
 * A foot fighter on guard with a polearm ready can brace against it: the
 * horse shies, and the rider is thrown (a lost turn and a fall) without a
 * blow. Brought to sword range before the charge, a rider gets down with no
 * charge at all: there's no room for one.
 */
export const CHARGE = {
  /** The tick the charge comes on (or the rider gets down), unless the horse says otherwise. */
  ticks: 1,
  /** The charge's blow, by the weapon it's made with. */
  long: { power: 1.35, accuracy: 0.2, knockdown: 0.3 },
  main: { power: 1.2, accuracy: 0.15, knockdown: 0.15 },
  /** Chance a polearm ready stops the charge: standing, on guard. */
  brace: { stand: 0, guard: 0.3 },
  /** A rider is a moving target: missiles' hit chance against them. */
  moving: 0.1,
  /** Damage a rider thrown by a braced polearm takes in the fall. */
  fall: 6,
};

/**
 * The horses. `power`, `accuracy` and `knockdown` add to the charge's (power
 * multiplies); `ticks` and `moving` replace CHARGE's: a horse archer's
 * mount stands longer under fire, and harder to hit. `brace` adds
 * to the chance a braced polearm stops it: a barded warhorse is harder to
 * turn.
 */
export const MOUNTS = {
  destrier: {
    id: 'destrier', name: 'Destrier', warrior: 'knight', knockdown: 0.05, brace: -0.1,
  },
  'arab-horse': {
    id: 'arab-horse', name: 'Arabian horse', warrior: 'mamluk', power: 0.9,
  },
  jennet: {
    id: 'jennet', name: 'Jennet', warrior: 'conquistador', accuracy: 0.1, knockdown: 0.05,
  },
  'steppe-pony': {
    id: 'steppe-pony', name: 'Steppe pony', warrior: 'mongol', ticks: 3, moving: 0.15,
  },
  mustang: {
    id: 'mustang', name: 'War pony', warrior: 'comanche', ticks: 3, moving: 0.2, accuracy: 0.1,
  },
  'kiso-horse': {
    id: 'kiso-horse', name: 'Kiso horse', warrior: 'samurai', ticks: 2,
  },
};

export const MOUNT_IDS = Object.keys(MOUNTS);
/** The horse each mounted warrior rides. */
export const MOUNT_OF = Object.fromEntries(MOUNT_IDS.map((id) => [MOUNTS[id].warrior, id]));
