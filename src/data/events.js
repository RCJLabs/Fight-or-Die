/**
 * Events between rounds. From round 2, a round's shop may open with an
 * event, drawn from the run's seed and its last result (rollEvent in
 * src/engine/run.js). Offers wait for you to take them or let them pass
 * (Run.takeEvent); a gift just happens.
 *
 *   kind      'offer' (pay its cost to take it) or 'gift'
 *   weight    how often it comes up, among the events that can
 *   after     'win' or 'loss': only right after that result
 *   discount  share of the item's market price you pay (smith, veteran)
 *   gold      gold it gives (spoils)
 *   cost      gold it asks (the surgeon, for a lingering wound)
 *   level     wound level carried into the next fight (1 = light)
 *
 * Like items, each has a historical `note`.
 */
export const EVENT_RULES = {
  /** How often a round from round 2 on opens with an event. */
  chance: 0.4,
};

export const EVENTS = {
  smith: {
    id: 'smith',
    name: 'Travelling smith',
    desc: 'Improves one of your items by a star, for half the market price.',
    kind: 'offer',
    weight: 2,
    discount: 0.5,
    note: 'Armies on campaign brought smiths and armourers to mend and refit their gear. Roman legionary fortresses had their own workshops (fabricae).',
  },
  veteran: {
    id: 'veteran',
    name: 'Old veteran',
    desc: 'Teaches you one of your culture’s techniques, for half the market price.',
    kind: 'offer',
    weight: 1.5,
    discount: 0.5,
    note: 'Fighting skill passed from old soldiers to young ones. Vegetius, writing around 400 AD, wanted recruits drilled every day by experienced instructors.',
  },
  caravan: {
    id: 'caravan',
    name: 'Merchant caravan',
    desc: 'Sells a piece of gear from the next tier up, before your market has it.',
    kind: 'offer',
    weight: 1.5,
    note: 'Arms travelled with trade. Frankish blades reached Scandinavia and beyond in numbers, though Carolingian edicts banned selling swords and mail to outsiders. Getting gear early is the game’s liberty.',
  },
  spoils: {
    id: 'spoils',
    name: 'Spoils of war',
    desc: 'Your beaten rival’s purse.',
    kind: 'gift',
    weight: 2,
    after: 'win',
    gold: 3,
    note: 'Victors stripped the field and ransomed their noble captives. After Poitiers (1356) the English held King John II of France, ransomed for three million gold écus.',
  },
  wound: {
    id: 'wound',
    name: 'Lingering wound',
    desc: 'A light wound from your last fight, carried into the next one unless a surgeon treats it.',
    kind: 'offer',
    weight: 2,
    after: 'loss',
    cost: 3,
    level: 1,
    note: 'Wounds that did not kill often festered. Army surgeons worked on campaign: in 1537 Ambroise Paré found that soldiers whose gunshot wounds he dressed with a mild salve, instead of boiling oil, did better.',
  },
};

export const EVENT_IDS = Object.keys(EVENTS);
