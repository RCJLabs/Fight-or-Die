/**
 * Duel customs: real dueling traditions as the rules a fight is fought by
 * (combat.js, simulateFight opts.custom). A custom changes how a fight
 * ends; a fighter it puts out of the fight is out as if dead (combat.js
 * `dead`), with its own cause, but alive.
 *
 *   yieldAt  the badly hurt yield instead of fighting on: a fighter whose
 *            blood falls to this or less, still alive, gives up the fight
 *            (cause 'yielded')
 *   wound    the first wound this bad or worse (a level, 1–3:
 *            formulas.js WOUND_THRESHOLDS), anywhere, ends the fight: the
 *            wounded side loses (cause 'first blood'). At 3 only a limb's
 *            counts: a wound that bad to the head or torso kills.
 *   holdGround  no one gives ground: once the fight has closed to a range,
 *            neither can step back out of it (combat.js minBand). A clinch
 *            can still be broken, back to sword range.
 *   shields  each fighter who carries a shield has this many of it, used up
 *            in turn. A miss with the shield in play lands on it, and a
 *            shield splits once the blows it has stopped (each the heaviest
 *            the weapon has, as hard as it would have landed) come to
 *            shieldToughness for every kg it weighs. The last one gone,
 *            they fight on without.
 *   crowd    a crowd watches, and its favor goes to bold, bloody fighting:
 *            each fighter's, from 0 up to `max` (combat.js `favor`), wins
 *            `blood` for every point of damage they deal and `bold` for
 *            every blow they swing at sword range or in the clinch, and
 *            loses `back` for every step back they try and `guard` for
 *            every turn behind their guard.
 *   appealAt the beaten appeal for mercy: a fighter whose blood falls to
 *            this or less, still alive, is out of the fight, and the crowd
 *            decides. With its favor at `missio` or more they are spared
 *            (cause 'missio', out alive); without it, killed (cause
 *            'iugula'). A run's loss by missio costs no life (run.js
 *            recordResult).
 *
 * The holmgang was fought on a cloak, but its fights open at their usual
 * range: started at sword range with no stepping back, the clinch fighters
 * (Tlingit, Hawaiian Koa) won seven fights in ten and the archers (Persian,
 * Egyptian) three in ten, taking the bows away or not; opening as usual,
 * no warrior moves more than 6 points. Nor does it end at blood on the
 * cloak, as the sagas have it (the more wounded man paid three marks of
 * silver to go free): To first blood showed that a fight ended by the first
 * bleeding wound is over before anything else counts.
 *
 * First blood is at 3, a disabling wound, not 2: at 2 the first good hit
 * ended most fights in under 3 ticks, before footwork, the clinch or
 * bleeding came into it, and the unarmored lost three fights in four
 * (`npm run sim -- drafts --custom first-blood`).
 *
 * The run twists that bring one (data/mutators.js) fight every round of
 * the run by it, the rival bots' and the champions' fights included.
 */
export const CUSTOMS = {
  trial: {
    id: 'trial',
    name: 'Trial by combat',
    yieldAt: 30,
  },
  'first-blood': {
    id: 'first-blood',
    name: 'To first blood',
    wound: 3,
  },
  holmgang: {
    id: 'holmgang',
    name: 'Holmgang',
    holdGround: true,
    shields: 3,
    shieldToughness: 10,
  },
  munus: {
    id: 'munus',
    name: 'Munus',
    crowd: { blood: 1, bold: 6, back: 10, guard: 5, max: 100 },
    appealAt: 30,
    missio: 50,
  },
};

export const CUSTOM_IDS = Object.keys(CUSTOMS);
