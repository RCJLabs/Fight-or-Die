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
};

export const CUSTOM_IDS = Object.keys(CUSTOMS);
