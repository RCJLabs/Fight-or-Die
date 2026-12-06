/**
 * Warrior mastery: alternate starting kits, and the mastery levels that
 * unlock them.
 *
 * Mastery comes from playing a warrior: its XP is the fights it has won plus
 * MASTERY.crownXp for each crown, read from the warrior's record (the
 * client keeps those; src/engine has no part in it). At MASTERY.kitLevel a
 * warrior's alternate kit can start a run instead of its usual one
 * (run.js createRun `kit`). The other levels are cosmetic.
 *
 * Each alternate kit is the same warrior from another era or in another
 * role, drawn from the warrior's own culture's gear, at about the price of
 * the usual kit. `npm run sim -- kits` measures each against the usual one.
 */
export const MASTERY = {
  /** XP for a crown, over the fight it took (each fight won is 1). */
  crownXp: 3,
  /** The XP each level needs, from level 1 up. */
  levels: [
    { level: 1, xp: 5, unlock: 'A bronze mastery badge' },
    { level: 2, xp: 15, unlock: 'A silver trim on your warrior’s tunic' },
    { level: 3, xp: 30, unlock: 'An alternate starting kit' },
    { level: 4, xp: 50, unlock: 'A silver mastery badge' },
    { level: 5, xp: 80, unlock: 'A gold trim and a gold badge: mastered' },
  ],
  /** The level that unlocks the alternate kit. */
  kitLevel: 3,
};

/**
 * One alternate kit per warrior: name, what changes, the kit (slot → item
 * id, all ★) and a note on its history. Where the kit takes a liberty, the
 * note says so.
 */
export const ALT_KITS = {
  samurai: {
    name: 'Genpei archer',
    kit: { ranged: 'yumi', dagger: 'tanto', torso: 'do-maru' },
    note: 'In the Genpei War (1180–1185) a samurai fought first with the bow, often from horseback; the sword mattered less until later centuries.',
  },
  knight: {
    name: 'Man-at-arms',
    kit: { main: 'arming-sword', dagger: 'bollock-dagger', shield: 'heater-shield', torso: 'mail-hauberk', arms: 'vambraces' },
    note: 'A 14th-century man-at-arms on foot: early plate on the arms over mail, and a dagger for the close work instead of the lance.',
  },
  viking: {
    name: 'Skirmisher',
    kit: { ranged: 'viking-javelins', main: 'bearded-axe', shield: 'round-shield' },
    note: 'Throwing spears opened many Viking-age fights; the sagas praise men who could throw two at once.',
  },
  roman: {
    name: 'Republican hastatus',
    kit: { ranged: 'pilum', main: 'gladius', shield: 'scutum', head: 'galea' },
    note: 'Poorer legionaries of the Republic often wore a small breastplate and a helmet rather than mail. Here the helmet stands for both.',
  },
  spartan: {
    name: 'Linen hoplite',
    kit: { long: 'dory', shield: 'aspis', torso: 'linothorax' },
    note: 'By the 5th century BC many hoplites wore the linothorax, a cuirass of glued linen, and fought with the spear alone.',
  },
  aztec: {
    name: 'Atlatl skirmisher',
    kit: { ranged: 'atlatl', main: 'macuahuitl', shield: 'chimalli' },
    note: 'Aztec battles opened with atlatl darts and sling stones before the warriors closed with the macuahuitl.',
  },
  mongol: {
    name: 'Heavy horse archer',
    kit: { ranged: 'mongol-bow', main: 'mongol-saber', head: 'mongol-helm' },
    note: 'The heavier Mongol cavalry wore helmets and armor and shot from closer in than the light horse archers.',
  },
  zulu: {
    name: 'Before Shaka',
    kit: { ranged: 'isijula', main: 'iklwa', shield: 'isihlangu' },
    note: 'Before Shaka’s reforms (c. 1816) Nguni warriors threw light spears from a distance. Shaka made the stabbing iklwa the main weapon; this kit carries both.',
  },
  celt: {
    name: 'Gaesum thrower',
    kit: { ranged: 'gaesum', main: 'la-tene-sword', shield: 'celt-shield' },
    note: 'Celtic warriors threw the gaesum, a heavy iron javelin, before the charge; Roman writers named a whole band of fighters, the Gaesatae, after it.',
  },
  janissary: {
    name: 'Early janissary',
    kit: { ranged: 'turkish-bow', dagger: 'bicak', shield: 'kalkan' },
    note: 'The first janissaries (c. 1400) were archers who also carried shields and knives; firearms and the yatagan came to define them later.',
  },
  rajput: {
    name: 'Spear and shield',
    kit: { long: 'bhala', main: 'khanda', shield: 'dhal' },
    note: 'The dhal shield and the bhala spear were as much a part of Rajput war gear as the khanda.',
  },
  ming: {
    name: 'Mandarin-duck squad',
    kit: { long: 'qiang', main: 'dao', shield: 'tengpai' },
    note: 'Qi Jiguang’s mandarin-duck squads (1550s) paired rattan-shield men with spearmen. One fighter carries both roles here.',
  },
  egyptian: {
    name: 'Old Kingdom spearman',
    kit: { long: 'egypt-spear', dagger: 'egypt-dagger', shield: 'egypt-shield', torso: 'egypt-linen' },
    note: 'Before the chariot era, Egyptian infantry fought with spear, shield and dagger; the khopesh arrived with the New Kingdom.',
  },
  persian: {
    name: 'Herodotus’s Immortal',
    kit: { long: 'persian-spear', main: 'akinakes', shield: 'spara', head: 'tiara' },
    note: 'Herodotus describes Persian infantry with short spears, daggers and wicker shields, wearing soft felt caps.',
  },
  mamluk: {
    name: 'Lancer',
    kit: { long: 'mamluk-lance', main: 'mamluk-sword', shield: 'turs', torso: 'jubba' },
    note: 'Furusiyya training drilled the lance as hard as the bow, and a Mamluk charge led with it.',
  },
  landsknecht: {
    name: 'Doppelsöldner',
    kit: { long: 'ls-halberd', main: 'katzbalger' },
    note: 'Men on double pay fought in the front ranks with halberds and two-handed swords, and wore what armor they could afford.',
  },
  gladiator: {
    name: 'Murmillo',
    kit: { main: 'glad-gladius', shield: 'glad-scutum', head: 'murmillo-helm' },
    note: 'The murmillo fought like a legionary: a tall shield, the gladius and a broad crested helmet. He was often matched against the retiarius.',
  },
  hussite: {
    name: 'Pavisier',
    kit: { main: 'tesak', shield: 'pavise', torso: 'hussite-gambeson' },
    note: 'Each Hussite war wagon carried pavisiers, men with tall standing shields who covered the crossbowmen and gunners.',
  },
  maori: {
    name: 'Kotaha raider',
    kit: { ranged: 'kotaha', main: 'patu', torso: 'pake' },
    note: 'The kotaha, a whip-sling, threw darts into a fortified pā before an assault. The pake was a flax rain cape worn on the march.',
  },
  comanche: {
    name: 'Lancer',
    kit: { long: 'comanche-lance', dagger: 'comanche-knife', shield: 'buffalo-shield', torso: 'comanche-shirt' },
    note: 'The lance was the weapon of the boldest Comanche warriors, who had to ride in close to use it.',
  },
  inca: {
    name: 'Chuki spearman',
    kit: { long: 'chuki', main: 'champi', head: 'inca-helm' },
    note: 'Inca armies fielded spearmen with the chuki alongside the slingers and the club-men.',
  },
  apache: {
    name: 'Lance and shield',
    kit: { long: 'apache-lance', main: 'apache-club', shield: 'apache-shield' },
    note: 'Apache warriors also carried lances and round rawhide shields, mostly on horseback.',
  },
  varangian: {
    name: 'Axe-bearer',
    kit: { long: 'varangian-axe' },
    note: 'Byzantine writers called the Varangian Guard the axe-bearing barbarians. This kit is the axe alone, carried two-handed.',
  },
  shaolin: {
    name: 'Monk soldier',
    kit: { long: 'shaolin-staff', main: 'monk-dao', dagger: 'shaolin-quan', torso: 'monk-robe' },
    note: 'The monk soldiers who fought Japanese pirates in the 1550s carried the dao as well as the staff.',
  },
  conquistador: {
    name: 'Ballestero',
    kit: { ranged: 'ballesta', main: 'conq-sword', torso: 'escaupil' },
    note: 'Crossbowmen outnumbered arquebusiers in the early conquests; Cortés had more crossbows than guns.',
  },
  moro: {
    name: 'Sea raider',
    kit: { ranged: 'moro-javelins', main: 'kris', shield: 'taming' },
    note: 'Raiders from Sulu and Mindanao threw javelins and fought behind the round taming shield.',
  },
  ethiopian: {
    name: 'Spearman',
    kit: { long: 'tor', ranged: 'eth-javelins', shield: 'gasha' },
    note: 'Most Ethiopian soldiers fought with spear, javelins and shield; the shotel was a weapon for a few.',
  },
  joseon: {
    name: 'Dangpa and shield',
    kit: { long: 'dangpa', main: 'hwando', shield: 'deungpae' },
    note: 'The Muyejebo (1598) taught the dangpa trident and the rattan shield to Joseon’s close-combat troops.',
  },
  agojie: {
    name: 'Before muskets',
    kit: { ranged: 'agojie-bow', main: 'agojie-cutlass', dagger: 'agojie-knife', torso: 'agojie-tunic' },
    note: 'The first Agojie units of the 1700s fought with bows; muskets came with the trade along the coast.',
  },
  akali: {
    name: 'Spearman',
    kit: { long: 'barchha', main: 'tulwar', head: 'dastar-bunga' },
    note: 'Akali Nihang warriors carried the barchha spear as well as the tulwar and the chakram.',
  },
  tlingit: {
    name: 'Archer',
    kit: { ranged: 'tlingit-bow', dagger: 'double-dagger', torso: 'hide-tunic' },
    note: 'Tlingit war parties carried bows as well as daggers and clubs, and opened a raid at range when they could.',
  },
  hawaiian: {
    name: 'Ihe thrower',
    kit: { long: 'ihe', main: 'leiomano', dagger: 'pahoa' },
    note: 'The ihe, a throwing spear, was a warrior’s first weapon. Catching or dodging thrown spears was a trained skill.',
  },
  highlander: {
    name: 'Pistol and dirk',
    kit: { ranged: 'highland-pistol', main: 'broadsword', dagger: 'dirk' },
    note: 'Many Highland gentlemen fired a pistol before the charge and fought on with broadsword and dirk, without the targe.',
  },
  haudenosaunee: {
    name: 'Slat-armored warrior',
    kit: { main: 'ball-club', shield: 'hau-shield', torso: 'hau-slat-armor' },
    note: 'Before firearms, Haudenosaunee warriors wore armor of wooden slats; muskets made it useless in the 1600s.',
  },
};
