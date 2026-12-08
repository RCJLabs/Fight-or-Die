/**
 * Eras: the warriors of one age or region, for era drafts. The era twists
 * (data/mutators.js, effect `era`) bring one to a run: the draft offers
 * only its warriors (any of them, recruited or not, as the daily does),
 * the rivals and champions come from them, a nemesis of another age stays
 * away, and online the run meets only ghosts of runs under the same
 * twist. Gear needs no rule of its own: the shop sells only your own
 * culture's, and spoils come from the beaten.
 *
 * A warrior may belong to more than one era (the Ming soldier fought in
 * the Middle Ages, the age of gunpowder and the Pacific). An era needs at
 * least as many warriors as the draft has seats (lobby.js), six.
 */
export const ERAS = {
  ancient: {
    id: 'ancient',
    name: 'Bronze and Iron',
    warriors: ['egyptian', 'persian', 'spartan', 'celt', 'roman', 'gladiator'],
    note: 'From the chariots of New Kingdom Egypt to the Roman arena, some 1,600 years. Persia fought the Greeks and ruled Egypt; Rome conquered Gaul, and trained captives as gladiators.',
  },
  medieval: {
    id: 'medieval',
    name: 'The Middle Ages',
    warriors: ['viking', 'varangian', 'knight', 'samurai', 'mongol', 'mamluk', 'rajput', 'hussite', 'ming'],
    note: 'From the Viking raids to the Hussite wars, about 800 to 1450. Many of these met: the Mamluks beat the Mongols at Ain Jalut in 1260, the samurai threw back two Mongol invasions, and Vikings served Byzantium as its Varangian Guard.',
  },
  americas: {
    id: 'americas',
    name: 'The Americas',
    warriors: ['aztec', 'inca', 'conquistador', 'comanche', 'apache', 'haudenosaunee', 'tlingit'],
    note: 'Cortés took Tenochtitlan in 1521, and Pizarro’s men the Inca Empire in the 1530s. To the north, the Haudenosaunee held the balance between the empires for two centuries, and the Comanche and Apache kept their lands into the 1870s and 1880s.',
  },
  gunpowder: {
    id: 'gunpowder',
    name: 'The Gunpowder Age',
    warriors: ['janissary', 'landsknecht', 'conquistador', 'ming', 'shaolin', 'joseon', 'ethiopian', 'agojie', 'akali', 'highlander', 'zulu', 'moro'],
    note: 'From about 1450, firearms spread across the world, but blades, spears and shields still decided many fights: the Janissaries carried muskets and yatagans, the Highlanders charged with broadsword and targe, and the Zulu closed with the stabbing spear.',
  },
  pacific: {
    id: 'pacific',
    name: 'The Pacific',
    warriors: ['maori', 'hawaiian', 'moro', 'tlingit', 'samurai', 'joseon', 'ming'],
    note: 'The peoples of the Pacific and its rim: Māori and Hawaiian warriors of the islands, the Moro of the southern Philippines, the Tlingit of the Northwest Coast, and Japan, Korea and Ming China, whose armies and fleets met in the Imjin War of 1592–1598.',
  },
};

export const ERA_IDS = Object.keys(ERAS);
