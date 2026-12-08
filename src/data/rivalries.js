/**
 * Real rivalries: pairs of warriors whose peoples really met in battle.
 * When the two fight, the VS card tells the story of one battle between
 * them, and the chronicle (src/data/chronicles.js) lists each warrior's.
 * Winning one earns an achievement: History repeats as the side that won
 * the battle, Rewrite history as the side that lost it.
 *
 *   a, b    the two warriors (WARRIORS ids), in no particular order
 *   won     which of them won the battle
 *   battle  where and when: "Ain Jalut, 1260"
 *   text    the story, at most RIVALRY_RULES.textMax characters, so it fits
 *           the VS card on a phone
 *
 * Only pairs whose peoples fought in the warriors' eras, or close to them:
 * a battle a century off the era is named with its year, so the card
 * doesn't pretend otherwise. Like the chronicles, text only: nothing here
 * changes a fight, so it stays out of the rules stamp.
 */
export const RIVALRY_RULES = {
  textMax: 170,
};

export const RIVALRIES = [
  {
    a: 'spartan', b: 'persian', won: 'spartan', battle: 'Plataea, 479 BC',
    text: 'A year after Thermopylae, the Spartans led the Greek line at Plataea, broke the Persian army and killed its general, Mardonius.',
  },
  {
    a: 'egyptian', b: 'persian', won: 'persian', battle: 'Pelusium, 525 BC',
    text: 'Cambyses II of Persia beat the pharaoh Psamtik III at Pelusium and took Egypt. A later tale says his men carried cats, sacred to Egypt, before them.',
  },
  {
    a: 'roman', b: 'celt', won: 'roman', battle: 'Alesia, 52 BC',
    text: 'Caesar walled Vercingetorix into Alesia, then held a second wall against the Gallic army sent to save him. Vercingetorix surrendered, and Gaul with him.',
  },
  {
    a: 'roman', b: 'gladiator', won: 'roman', battle: 'Spartacus’s last battle, 71 BC',
    text: 'Spartacus’s gladiators beat Roman army after army until Crassus caught them in 71 BC. Six thousand captives were crucified along the Appian Way.',
  },
  {
    a: 'roman', b: 'persian', won: 'persian', battle: 'Edessa, AD 260',
    text: 'At Edessa, Shapur I of Persia beat a Roman army and took the emperor Valerian prisoner, the first Roman emperor ever captured in war.',
  },
  {
    a: 'mongol', b: 'mamluk', won: 'mamluk', battle: 'Ain Jalut, 1260',
    text: 'The Mamluks under Qutuz and Baybars drew the Mongols into the hills at Ain Jalut and broke them there. The Mongols never reached Egypt.',
  },
  {
    a: 'mongol', b: 'samurai', won: 'samurai', battle: 'Hakata Bay, 1274 and 1281',
    text: 'Kublai Khan’s fleets twice sailed for Japan. Samurai held the shore at Hakata Bay, and storms, later called the kamikaze, wrecked the invaders’ ships.',
  },
  {
    a: 'mongol', b: 'knight', won: 'mongol', battle: 'Legnica, 1241',
    text: 'At Legnica the Mongols drew Polish and German knights into a pursuit and cut them down. Duke Henry the Pious died on the field.',
  },
  {
    a: 'mongol', b: 'ming', won: 'ming', battle: 'Dadu, 1368',
    text: 'As the first Ming emperor’s army marched on Dadu, today’s Beijing, the last Yuan emperor fled north to the steppe. Mongol rule over China was over.',
  },
  {
    a: 'knight', b: 'mamluk', won: 'mamluk', battle: 'Mansurah, 1250',
    text: 'At Mansurah the Mamluks let crusader knights charge into the town, then cut them down in its narrow streets. Two months later King Louis IX was their prisoner.',
  },
  {
    a: 'knight', b: 'hussite', won: 'hussite', battle: 'Domažlice, 1431',
    text: 'Five crusades of the Empire’s knights failed against the Hussites. At Domažlice, it’s said, the crusaders fled when they heard the Hussites’ hymn.',
  },
  {
    a: 'knight', b: 'janissary', won: 'janissary', battle: 'Varna, 1444',
    text: 'At Varna the young King Władysław of Poland and Hungary charged the Sultan’s janissaries with his knights. He was killed, and the crusade died with him.',
  },
  {
    a: 'knight', b: 'landsknecht', won: 'landsknecht', battle: 'Pavia, 1525',
    text: 'At Pavia the French king led his knights into Spanish arquebus fire and landsknecht pikes. His army was cut apart, and Francis I was taken prisoner.',
  },
  {
    a: 'knight', b: 'varangian', won: 'knight', battle: 'Dyrrhachium, 1081',
    text: 'Fifteen years after Hastings, English exiles in the Varangian Guard charged the Norman knights at Dyrrhachium. Cut off, the last died in a burning church.',
  },
  {
    a: 'janissary', b: 'mamluk', won: 'janissary', battle: 'Marj Dabiq, 1516',
    text: 'At Marj Dabiq the Mamluk cavalry rode into Ottoman guns. Sultan al-Ghawri died on the field, and within a year the Ottomans held Cairo.',
  },
  {
    a: 'janissary', b: 'landsknecht', won: 'landsknecht', battle: 'Vienna, 1529',
    text: 'Suleiman the Magnificent besieged Vienna, but landsknechts and the city’s garrison held the walls until the Ottomans, short of time and food, turned for home.',
  },
  {
    a: 'janissary', b: 'persian', won: 'janissary', battle: 'Chaldiran, 1514',
    text: 'At Chaldiran the Safavid Persian cavalry charged the Ottoman line, and the janissaries’ muskets and cannon broke the charge. Selim I rode on to Tabriz.',
  },
  {
    a: 'janissary', b: 'ethiopian', won: 'ethiopian', battle: 'Wayna Daga, 1543',
    text: 'Imam Ahmad of Adal, with Ottoman musketeers, had nearly conquered Ethiopia. At Wayna Daga the emperor Gelawdewos and his Portuguese allies beat him; Ahmad fell.',
  },
  {
    a: 'samurai', b: 'joseon', won: 'joseon', battle: 'Haengju, 1593',
    text: 'At Haengju a small Korean garrison under Gwon Yul threw back a far larger Japanese army. Women carried stones to the walls in their aprons, it’s said.',
  },
  {
    a: 'samurai', b: 'ming', won: 'ming', battle: 'Pyongyang, 1593',
    text: 'Ming China sent an army to save Korea from the Japanese invasion. Its general, Li Rusong, stormed Pyongyang and drove out Konishi Yukinaga’s samurai.',
  },
  {
    a: 'samurai', b: 'shaolin', won: 'shaolin', battle: 'Wengjiagang, 1553',
    text: 'Shaolin monks went to war against the wokou, sea raiders from Japan and from China’s own coast. Near Shanghai in 1553, a band of monks routed them.',
  },
  {
    a: 'conquistador', b: 'aztec', won: 'conquistador', battle: 'Tenochtitlan, 1521',
    text: 'Driven from Tenochtitlan on the Noche Triste in 1520, Cortés came back with brigantines and tens of thousands of Tlaxcalan allies, and took the city.',
  },
  {
    a: 'conquistador', b: 'inca', won: 'conquistador', battle: 'Cajamarca, 1532',
    text: 'At Cajamarca, Pizarro’s 168 Spaniards ambushed the emperor Atahualpa in the town square, killed thousands of his mostly unarmed men and took him prisoner.',
  },
  {
    a: 'conquistador', b: 'moro', won: 'conquistador', battle: 'Lamitan, 1637',
    text: 'Spain fought the Moro sultanates for three centuries. In 1637 Governor Corcuera stormed Sultan Kudarat’s capital at Lamitan, but Kudarat escaped and fought on.',
  },
  {
    a: 'comanche', b: 'apache', won: 'comanche', battle: 'The southern plains, 1700s',
    text: 'Mounted on horses bred from Spanish stock, the Comanche drove the Apache off the southern plains through the 1700s, south into Texas and Mexico.',
  },
  {
    a: 'akali', b: 'rajput', won: 'akali', battle: 'Bhangani, 1688',
    text: 'At Bhangani the young Guru Gobind Singh, whose Khalsa the Akalis would serve, beat an alliance of Rajput hill kings.',
  },
];

/** The rivalry between two warriors, either way round, or null. */
export function rivalryOf(a, b) {
  return RIVALRIES.find((r) => (r.a === a && r.b === b) || (r.a === b && r.b === a)) ?? null;
}
