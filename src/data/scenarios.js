/**
 * Historical scenarios: short ladders after real battles, played outside a
 * run. You fight as one warrior with a fixed kit, three fights in a row;
 * before each you choose among a few items for some slots (`choices`) and
 * set your tactics. Nothing is bought, and blood doesn't carry over.
 *
 * Stars (engine/scenario.js scenarioStars):
 *   1  win all three fights (retry as often as you like)
 *   2  win each one at the first attempt
 *   3  the scenario's own `goal`, met in the fights you won:
 *        { kind: 'tactic', key, value }  every fight won with that tactic
 *        { kind: 'blood', min }          every fight won with at least min blood left
 *        { kind: 'without', slot }       the last fight won with that slot empty
 *        { kind: 'ticks', max }          the last fight won in max ticks or fewer
 *
 * Fields:
 *   warriorId  who you fight as (their passive and synergies)
 *   kit        slot → item id: what you always carry (quality 1)
 *   choices    slot → [item id or null, ...]: the first is the default;
 *              null leaves the slot empty
 *   perks      your trainings
 *   fights     [{ name, warriorId, kit: { slot: id or [id, q] }, perks,
 *              relics, tactics, arena, text }]: `text` is read before it
 *   intro, outro, lost: the narration around the ladder
 *   note       the history, and where the scenario takes liberties
 *
 * Win rates (`npm run sim -- scenarios`, December 2026) are in the README.
 * Each fight is meant to be won at about even odds with the defaults, and
 * at better than two in three with the right choices and tactics.
 */
export const SCENARIOS = [
  {
    id: 'thermopylae',
    name: 'Thermopylae',
    date: '480 BC',
    place: 'The pass of Thermopylae, Greece',
    warriorId: 'spartan',
    kit: { shield: 'aspis', head: 'corinthian-helm', legs: 'knemides' },
    choices: {
      long: ['dory', null],
      main: ['xiphos', 'kopis'],
      torso: ['linothorax', 'bronze-cuirass'],
    },
    perks: ['phalanx-drill'],
    intro:
      'Xerxes has crossed the Hellespont with the largest army anyone has seen. Between the mountain and the sea, in a pass a few strides wide, King Leonidas waits with his three hundred and a few thousand allies. Hold it.',
    fights: [
      {
        name: 'Median spearman',
        warriorId: 'persian',
        kit: { long: 'persian-spear', main: 'akinakes', shield: 'spara', torso: 'persian-tunic', head: 'tiara' },
        perks: ['spara-wall'],
        tactics: { range: 'press', target: 'any', tempo: 'relentless' },
        arena: 'heat',
        text: 'The first day. Xerxes sends the Medes and the Cissians against the wall. They come on in waves, behind wicker shields.',
      },
      {
        name: 'Immortal',
        warriorId: 'persian',
        kit: { ranged: 'persian-bow', long: ['persian-spear', 2], main: 'akinakes', shield: 'spara', torso: 'persian-scale', head: 'tiara' },
        perks: ['ten-thousand'],
        tactics: { range: 'hold', target: 'any', tempo: 'balanced' },
        arena: 'heat',
        text: 'The Medes break. Xerxes sends his own guard, the Ten Thousand, the Immortals. Their arrows darken the sky, and they do no better.',
      },
      {
        name: 'Immortal of the mountain path',
        warriorId: 'persian',
        kit: { long: ['persian-spear', 2], main: 'sagaris', shield: ['spara', 2], torso: ['persian-scale', 2], head: 'persian-helm' },
        perks: ['ten-thousand', 'spara-wall'],
        tactics: { range: 'balanced', target: 'torso', tempo: 'relentless' },
        arena: 'heat',
        text: 'The third morning. A local man, Ephialtes, has shown the Persians the path over the mountain, and the Immortals are behind you. Leonidas sends the allies home and stays.',
      },
    ],
    goal: { kind: 'without', slot: 'long', text: 'Win the last fight with no spear: by then, Herodotus says, their spears were broken.' },
    outro:
      'You held the pass. History did not: on the third day Leonidas and his men died to the last, fighting, Herodotus says, with swords, and then with hands and teeth.',
    lost: 'The pass falls. Xerxes marches on Athens.',
    note: 'Herodotus (Histories VII) tells the story. The scenario follows his three days; the fighters are generic Medes and Immortals, and you fight as one Spartan, not as Leonidas.',
  },
  {
    id: 'gqokli',
    name: 'Gqokli Hill',
    date: '1818',
    place: 'Gqokli Hill, on the White Mfolozi River',
    warriorId: 'zulu',
    kit: { shield: 'isihlangu' },
    choices: {
      main: ['iklwa', 'iwisa'],
      ranged: [null, 'isijula'],
    },
    perks: ['stick-fighting', 'close-order-drill'],
    intro:
      'Zwide’s Ndwandwe, many times your number, have come to destroy the young Zulu kingdom. Shaka has drawn his regiments up on the top of Gqokli Hill, around a hollow where the reserves wait. Let them climb to you.',
    fights: [
      {
        name: 'Ndwandwe skirmisher',
        warriorId: 'zulu',
        kit: { ranged: 'isijula', main: 'iwisa', shield: 'isihlangu' },
        tactics: { range: 'hold', target: 'any', tempo: 'balanced' },
        arena: 'open-field',
        text: 'The Ndwandwe come up the slope throwing light spears, as everyone fought before Shaka. Close with them before they’ve thrown them all.',
      },
      {
        name: 'Ndwandwe veteran',
        warriorId: 'zulu',
        kit: { ranged: 'isijula', main: 'iklwa', shield: 'isihlangu' },
        perks: ['stick-fighting'],
        tactics: { range: 'balanced', target: 'any', tempo: 'relentless' },
        arena: 'heat',
        text: 'The day grows hot and there is no water on the hill. Zwide sends his veterans up, men who have learned to stab as well as throw.',
      },
      {
        name: 'Zwide’s son’s guard',
        warriorId: 'zulu',
        kit: { ranged: 'isijula', main: 'iklwa', shield: 'isihlangu' },
        perks: ['ibutho-veteran'],
        tactics: { range: 'press', target: 'torso', tempo: 'relentless' },
        arena: 'heat',
        text: 'Late in the day the Ndwandwe make one last rush, led by Zwide’s sons. Shaka sends in the reserves from the hollow.',
      },
    ],
    goal: { kind: 'blood', min: 40, text: 'Win every fight with 40 blood or more left: Shaka’s regiments held the hilltop with few losses.' },
    outro:
      'The Ndwandwe fall back to the river, and five of Zwide’s sons are dead. The war was not over; Shaka beat Zwide for good at the Mhlatuze a year later.',
    lost: 'The hilltop is overrun, and the Zulu kingdom ends before it began.',
    note: 'The battle is known mainly from Zulu oral tradition, written down in the 19th century; numbers and details differ between accounts. The Ndwandwe here use the Zulu warrior’s gear.',
  },
  {
    id: 'hastings',
    name: 'Hastings',
    date: '14 October 1066',
    place: 'Senlac Hill, near Hastings, England',
    warriorId: 'varangian',
    kit: { head: 'varangian-helm', torso: 'lorikion' },
    choices: {
      long: ['varangian-axe', 'varangian-spear'],
      main: [null, 'spathion'],
      shield: ['kite-shield', null],
    },
    perks: ['english-exiles'],
    intro:
      'Three weeks after beating Hardrada at Stamford Bridge, King Harold has marched his housecarls the length of England to meet Duke William. They form the shield wall on the ridge. You stand in the front rank with your axe.',
    fights: [
      {
        name: 'Norman crossbowman',
        warriorId: 'knight',
        kit: { ranged: 'crossbow', main: 'arming-sword', torso: 'mail-hauberk' },
        perks: ['conditioning'],
        tactics: { range: 'hold', target: 'head', tempo: 'balanced' },
        arena: 'open-field',
        text: 'The morning opens with William’s archers and crossbowmen shooting up the slope into the shields.',
      },
      {
        name: 'Breton knight',
        warriorId: 'knight',
        kit: { long: 'spear', main: 'arming-sword', shield: 'heater-shield', torso: 'mail-hauberk', head: 'mail-coif' },
        perks: ['conditioning'],
        tactics: { range: 'press', target: 'any', tempo: 'balanced' },
        arena: 'mud',
        text: 'The Breton horse on William’s left charges, breaks on the wall, and flees down the hill. Some of the English run after them into the marshy ground.',
      },
      {
        name: 'Odo’s household knight',
        warriorId: 'knight',
        kit: { long: 'spear', main: 'mace', shield: ['heater-shield', 2], torso: ['mail-hauberk', 2], head: ['mail-coif', 2] },
        perks: ['conditioning'],
        relics: ['battle-standard'],
        tactics: { range: 'press', target: 'head', tempo: 'relentless' },
        arena: 'open-field',
        text: 'Evening. William feigns flight to draw the wall apart, and Bishop Odo, with his mace, rallies the knights for the last attack on the king’s standard.',
      },
    ],
    goal: { kind: 'tactic', key: 'tempo', value: 'patient', text: 'Hold the shield wall: win every fight with Patient tempo.' },
    outro:
      'The wall holds and the Normans draw off at nightfall. It did not happen: Harold fell near his standard, and many of his housecarls with him. Some of the survivors went to Constantinople and served in the Varangian Guard.',
    lost: 'Harold falls under his standard. William will be crowned on Christmas Day.',
    note: 'There is no Anglo-Saxon warrior in the game yet. You fight as the Varangian, whose Guard took in many English exiles after 1066 (the English exiles training says so). Bishop Odo is shown with a club on the Bayeux Tapestry.',
  },
  {
    id: 'mohi',
    name: 'Mohi',
    date: 'April 1241',
    place: 'The Sajó River, Hungary',
    warriorId: 'mongol',
    kit: { main: 'mongol-saber', head: 'mongol-helm', arms: 'mongol-arm-guards' },
    choices: {
      ranged: ['mongol-bow', 'mongol-heavy-bow'],
      long: [null, 'mongol-lance'],
      torso: ['deel', 'leather-lamellar'],
    },
    perks: ['nerge'],
    intro:
      'King Béla’s army is camped behind a ring of wagons across the Sajó. In the night Batu forces the bridge while Subutai builds another crossing downstream. By dawn the Hungarians are surrounded.',
    fights: [
      {
        name: 'Bridge guard',
        warriorId: 'knight',
        kit: { ranged: 'crossbow', long: 'spear', shield: 'heater-shield', torso: 'mail-hauberk' },
        perks: ['conditioning'],
        tactics: { range: 'hold', target: 'any', tempo: 'balanced' },
        arena: 'night',
        text: 'Night. Hungarian crossbowmen hold the bridge, until Batu brings up stone-throwers and clears it.',
      },
      {
        name: 'Templar',
        warriorId: 'knight',
        kit: { long: 'spear', main: ['arming-sword', 2], shield: ['heater-shield', 2], torso: ['mail-hauberk', 2], head: ['mail-coif', 2] },
        perks: ['conditioning', 'half-swording'],
        tactics: { range: 'press', target: 'any', tempo: 'relentless' },
        arena: 'mud',
        text: 'The Templars’ master charges out of the wagon ring with his knights into the river meadows. Keep away from that charge.',
      },
      {
        name: 'Béla’s household knight',
        warriorId: 'knight',
        kit: { long: ['spear', 2], main: ['longsword', 2], shield: 'heater-shield', torso: ['mail-hauberk', 2], head: ['mail-coif', 2], legs: 'greaves' },
        perks: ['conditioning', 'ringen'],
        relics: ['armorers-mark'],
        tactics: { range: 'press', target: 'torso', tempo: 'relentless' },
        arena: 'open-field',
        text: 'The Mongols leave a gap in the ring, and the Hungarians stream through it, toward home. Béla’s household tries to break out with the king.',
      },
    ],
    goal: { kind: 'tactic', key: 'range', value: 'hold', text: 'Never let them close: win every fight holding distance.' },
    outro:
      'The road west through the gap was a trap: the Mongols rode down the fleeing army for two days. Béla escaped to the Adriatic coast.',
    lost: 'The knights break out across the river.',
    note: 'From the chronicles of Thomas of Split and Rogerius. The Templars’ master in Hungary, Rembald de Voczon, fought at Mohi; the knights here are the Knight’s 13th-century gear, not later plate.',
  },
  {
    id: 'constantinople',
    name: 'The fall of Constantinople',
    date: '29 May 1453',
    place: 'The Theodosian Walls, Constantinople',
    warriorId: 'janissary',
    kit: { main: 'yatagan', shield: 'kalkan', head: 'chichak' },
    choices: {
      ranged: ['turkish-bow', 'tufek'],
      torso: ['dolama', 'zirh-gomlek'],
    },
    perks: ['acemi-training'],
    intro:
      'Fifty-three days of siege, and the great guns have broken the land walls by the Lycus valley. Before dawn Mehmed sends in the irregulars, then the Anatolians, and last his janissaries.',
    fights: [
      {
        name: 'Genoese crossbowman',
        warriorId: 'knight',
        kit: { ranged: ['crossbow', 2], main: 'arming-sword', shield: 'heater-shield', torso: ['mail-hauberk', 2], head: 'mail-coif' },
        perks: ['conditioning'],
        tactics: { range: 'hold', target: 'any', tempo: 'balanced' },
        arena: 'night',
        text: 'In the dark the defenders shoot down from the stockade in the breach. Giovanni Giustiniani’s Genoese hold the worst of it.',
      },
      {
        name: 'Byzantine guardsman',
        warriorId: 'varangian',
        kit: { long: 'varangian-spear', main: 'spathion', shield: 'kite-shield', torso: 'lorikion', head: 'varangian-helm' },
        perks: ['guard-oath'],
        tactics: { range: 'balanced', target: 'any', tempo: 'patient' },
        arena: 'night',
        text: 'Giustiniani is wounded and carried off, and his men go with him. A small gate, the Kerkoporta, has been left open. The janissaries are on the wall.',
      },
      {
        name: 'The emperor’s last companion',
        warriorId: 'varangian',
        kit: { long: 'varangian-axe', main: 'paramerion', torso: 'klibanion', head: 'varangian-helm' },
        perks: ['guard-oath'],
        tactics: { range: 'press', target: 'torso', tempo: 'relentless' },
        arena: 'open-field',
        text: 'Dawn. Constantine XI, the last Roman emperor, throws off his regalia and goes into the fighting at the gate with the men who stayed with him.',
      },
    ],
    goal: { kind: 'ticks', max: 5, text: 'Be first onto the wall: win the last fight in 5 ticks or fewer.' },
    outro:
      'The city falls by mid-morning. Constantine’s body was never surely found. Tradition makes Hasan of Ulubat the first janissary on the wall, killed as he planted the flag.',
    lost: 'The assault breaks on the stockade, as the two before it did.',
    note: 'From the accounts of Nicolò Barbaro, Leonardo of Chios and Kritoboulos. The Varangian Guard was gone by 1453; its gear stands in for the last Byzantine guardsmen.',
  },
  {
    id: 'noche-triste',
    name: 'La Noche Triste',
    date: '30 June 1520',
    place: 'The Tlacopan causeway, Tenochtitlan',
    warriorId: 'aztec',
    kit: { main: 'macuahuitl', shield: 'chimalli' },
    choices: {
      ranged: ['atlatl', null],
      long: [null, 'tepoztopilli'],
      torso: ['ichcahuipilli', 'jaguar-tlahuiztli'],
    },
    perks: ['seizing-captives'],
    intro:
      'Moctezuma is dead and the city has risen against the Spaniards. At midnight, in the rain, Cortés tries to slip out along the western causeway with a portable bridge. A woman drawing water sees them and raises the alarm.',
    fights: [
      {
        name: 'Crossbowman on the causeway',
        warriorId: 'conquistador',
        kit: { ranged: 'ballesta', main: 'conq-sword', torso: 'escaupil' },
        perks: ['rodelero-drill'],
        tactics: { range: 'hold', target: 'any', tempo: 'balanced' },
        arena: 'rain',
        text: 'Canoes close in from both sides of the causeway. The rearguard turns to shoot.',
      },
      {
        name: 'Rodelero',
        warriorId: 'conquistador',
        kit: { main: 'conq-sword', shield: 'rodela', torso: 'escaupil', head: 'morion' },
        perks: ['rodelero-drill'],
        tactics: { range: 'press', target: 'any', tempo: 'relentless' },
        arena: 'night',
        text: 'The bridge is stuck fast at the first gap and the Spaniards are crowding onto it, sword-and-buckler men in front.',
      },
      {
        name: 'Alvarado’s rearguard',
        warriorId: 'conquistador',
        kit: { long: 'conq-halberd', main: 'conq-sword', torso: 'conq-mail', head: 'morion' },
        perks: ['rodelero-drill'],
        tactics: { range: 'balanced', target: 'head', tempo: 'relentless' },
        arena: 'night',
        text: 'Pedro de Alvarado, who ordered the massacre at the Feast of Toxcatl, commands the rearguard. The gaps are filling with the dead and their gold.',
      },
    ],
    goal: { kind: 'tactic', key: 'target', value: 'legs', text: 'Take captives, not lives: win every fight aiming at the legs.' },
    outro:
      'Hundreds of Spaniards and many more of their Tlaxcalan allies die on the causeway, many weighed down with gold. Cortés escapes, and is back within a year with a larger army.',
    lost: 'The Spaniards cross the last gap and get away to Tlacopan.',
    note: 'From Bernal Díaz del Castillo, who was there, and the Florentine Codex, Nahua accounts collected by Sahagún. Legend has Alvarado vault a gap on his lance; Díaz says it never happened.',
  },
];

export const SCENARIO_IDS = SCENARIOS.map((s) => s.id);
export const scenarioById = (id) => SCENARIOS.find((s) => s.id === id) ?? null;
