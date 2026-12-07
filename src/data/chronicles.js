/**
 * Warrior chronicles: a history page for each warrior, read from the
 * Warriors screen (godot/ui/chronicle.gd). The first chapter is open to
 * everyone; the others open with the warrior's mastery (kits.js MASTERY),
 * so playing a warrior teaches you about them. The VS card before a fight
 * gives one of the opponent's facts.
 *
 *   who     who they were: the people, the place, the time
 *   fought  how they really fought
 *   myth    a myth or a misreading, set against the history
 *   game    where the game takes liberties with them
 *   facts   short facts, one line each, for the VS card
 *
 * Their champion's chapter is the champion's note (champions.js).
 *
 * Text only: nothing here decides a fight or a run, so it isn't in the
 * rules stamp (replay.js), and changing it needs no server deploy. Like the
 * items' notes, it says so where the record is thin or disputed.
 */

export const CHRONICLE_RULES = {
  /** The chapters in order, and the mastery level each opens at. */
  chapters: [
    { id: 'who', title: 'Who they were', level: 0 },
    { id: 'fought', title: 'How they fought', level: 1 },
    { id: 'champion', title: 'Their champion', level: 2 },
    { id: 'myth', title: 'Myth and history', level: 3 },
  ],
  /** The longest a fact may be, to fit the VS card on a phone. */
  factMax: 140,
};

export const CHRONICLES = {
  samurai: {
    who: 'The samurai were Japan’s warrior class: mounted retainers who served a lord in return for land or a stipend. They rose to power in the Genpei War of 1180–1185 and fought Japan’s wars for four centuries, until the battles that unified the country around 1600.',
    fought: 'The early samurai was a mounted archer first: his calling was “the way of bow and horse” (kyūba no michi). In the long civil wars of the 1400s and 1500s armies grew, and samurai fought more often on foot with the spear, the yari, beside masses of ashigaru foot soldiers, and from the 1540s with matchlock guns. The sword was a sidearm and a mark of status more than the weapon that won battles.',
    myth: 'The samurai as a swordsman bound by a strict code of honor, bushidō, comes largely from the peaceful Edo period after 1600 and from writers of around 1900, such as Nitobe Inazō in Bushido: The Soul of Japan. Samurai of the war years changed sides when it paid, and their battle reports list far more wounds from arrows, and later bullets, than from swords.',
    game: 'The game lets a samurai carry the yumi, yari and katana together and fights on foot. A samurai of the Genpei War fought most of his battles from the saddle.',
    facts: [
      'The samurai’s bow, the yumi, is over two meters long and is gripped below the middle, not at the center.',
      'Portuguese matchlocks reached Japan in 1543; within a few decades Japanese armies fielded them by the thousand.',
      'Samurai armor was laced together from small lacquered scales or plates with silk or leather cord.',
    ],
  },
  knight: {
    who: 'Knights were Europe’s armored mounted elite: landholders or retainers who owed military service and fought as heavy cavalry. By the late 1300s, when this game’s knight belongs, they wore full plate armor and often fought on foot, as most men-at-arms did at Agincourt in 1415.',
    fought: 'On foot, a man in plate fought with the poleaxe, the longsword held in both hands, or a dagger in the grapple. The fight books of the time teach half-swording, gripping the blade with the left hand to drive the point into the gaps of an opponent’s armor, and wrestling to throw him down.',
    myth: 'Knights did not need cranes to get onto their horses and were not helpless if they fell. A full harness of plate weighed about 15 to 25 kg, spread over the whole body; men could run, climb and get up from the ground in it, as tests in reproduction armor show, though it tired them faster. The crane comes from a 1944 film of Henry V.',
    game: 'The game sets a knight against one opponent at a time. In war he fought in a company, beside other men-at-arms and archers, and the great battles of his age were often decided by archers, pikes or guns.',
    facts: [
      'The crane that lowers knights onto their horses comes from a 1944 film of Henry V, not from history.',
      'A full harness of plate weighed about 15 to 25 kg, less than many modern soldiers carry.',
      'Rich knights had their armor made to measure; Milan and Augsburg sold harnesses all over Europe.',
    ],
  },
  viking: {
    who: 'To go viking, in Old Norse, was to go raiding by sea: it was something you did, not who you were. From the attack on Lindisfarne in 793 to the battle of Stamford Bridge in 1066, Scandinavian raiders, traders and settlers reached from Newfoundland to Baghdad.',
    fought: 'Most Vikings fought with a spear and a round wooden shield. A sword was costly and marked a wealthy man; the axe was a cheaper tool and weapon in one. Helmets and mail shirts were rare outside the richest warriors. In battle, men locked their shields together in a shield wall.',
    myth: 'Vikings did not wear horned helmets. The one well-preserved helmet from the Viking Age, found at Gjermundbu in Norway, is a plain iron cap with a spectacle guard; the horns come from 19th-century art and from the costumes made for Wagner’s operas in 1876.',
    game: 'The game gives the Viking the Gjermundbu spectacle helm and a mail byrnie as their kit, which few raiders could have afforded together. Their Seafarer passive stands for the endurance of men who rowed their own longships.',
    facts: [
      'The only well-preserved Viking-age helmet, found at Gjermundbu in Norway, has no horns.',
      'Norse settlers reached Newfoundland around AD 1000: the site at L’Anse aux Meadows proves it.',
      'Runestones in Sweden remember men who died far away, in Serkland, the Muslim lands to the east.',
    ],
  },
  roman: {
    who: 'From the reforms of the late Republic, Rome’s legions became standing armies of citizen volunteers who served for up to twenty-five years, paid, drilled and fed by the state. A legion of about five thousand men could march, fight and build: roads, bridges and a fortified camp at every night’s stop.',
    fought: 'A legionary threw his heavy javelin, the pilum, just before contact: its long iron shank could punch through a shield and make it useless. Then he closed behind his big curved shield, the scutum, and stabbed with the short gladius from behind it. Legions fought in ordered lines, and fresh men could take the place of tired ones.',
    myth: 'The legionary in segmented plate, the lorica segmentata, is the famous picture, but for most of Rome’s history legionaries wore mail. The segmented armor was used for about two centuries, from around the time of Augustus, and mail outlasted it.',
    game: 'The game’s legionary wears segmented armor, with the Republic’s hastatus as the alternate kit; between them they span three centuries in which the soldier’s gear changed a great deal.',
    facts: [
      'Legionaries were drilled to march about 30 km in five hours with their kit, says the writer Vegetius.',
      'Every legion had its eagle; when three were lost in Germany in AD 9, Rome spent decades getting them back.',
      'Pieces of segmented armor turn up all over Rome’s frontiers: its straps and brass fittings often broke.',
    ],
  },
  spartan: {
    who: 'Sparta was a Greek city-state whose citizens, the Spartiates, were full-time soldiers. Boys were trained from about the age of seven in the agoge, and the citizens lived off the labor of the helots, a subject people who farmed their land. Sparta’s army was the most feared in Greece until Thebes defeated it at Leuctra in 371 BC.',
    fought: 'Spartans fought as hoplites: heavy infantry in a close-packed phalanx, each man with a big round shield, the aspis, a thrusting spear, the dory, about two and a half meters long, and a short sword in reserve. What set them apart was drill: they could change formation on the march, which other Greek armies of citizen farmers could not.',
    myth: 'The 300 at Thermopylae were not alone: about seven thousand Greeks held the pass at first, and those who stayed to the end included 700 Thespians and 400 Thebans as well as the Spartans. Nor did they fight bare-chested, as in films: they wore bronze.',
    game: 'The game’s Spartan carries the bronze panoply of the Persian Wars. By the late 400s many hoplites had swapped heavy bronze for linen or felt, or wore no body armor at all; the linen hoplite kit shows that.',
    facts: [
      'Spartans combed their long hair before battle: Persian scouts saw them doing it at Thermopylae, Herodotus says.',
      'Spartan mothers are said to have told their sons to come home with their shield, or on it.',
      'For centuries Sparta had no city walls: its army was its wall.',
    ],
  },
  aztec: {
    who: 'The jaguar warriors were one of the two great military orders of the Mexica, the people of Tenochtitlan who led the Aztec Empire; the other was the eagle warriors. A commoner could rise into the order by taking enemies alive in battle, four of them by most accounts, and its members went to war in jaguar skins.',
    fought: 'Mexica warriors opened with darts from the atlatl, a spear-thrower, and stones from slings, then closed with the macuahuitl, a wooden club edged with razor-sharp blades of obsidian, and the tepoztopilli, a thrusting spear edged the same way. Their armor was quilted cotton, ichcahuipilli, which stopped darts and arrows so well that the Spanish took it up.',
    myth: 'Mexica warfare often aimed to take captives for sacrifice, and that is sometimes said to be why the Spanish won. But the Mexica killed Spaniards readily enough, as on La Noche Triste in 1520; smallpox, and the tens of thousands of native allies who fought with the Spanish, weighed far more.',
    game: 'The game gives the jaguar warrior a passive for the clinch, for the captive-taking the Mexica prized: grappling an enemy alive was the skill that won rank.',
    facts: [
      'The macuahuitl’s obsidian edges were sharper than steel, but brittle: they chipped on armor and bone.',
      'Spanish soldiers swapped their own armor for Mexica quilted cotton, which was cooler and stopped arrows.',
      'A Mexica warrior’s war suit showed his rank: the more captives he took, the grander the suit he could wear.',
    ],
  },
  mongol: {
    who: 'In 1206 Temüjin united the steppe tribes and took the title Chinggis Khan. Within two generations his armies of horsemen built the largest contiguous land empire in history, from Korea to Hungary, before it split into rival khanates; the Mongol Yuan dynasty in China fell in 1368.',
    fought: 'Every Mongol warrior was a horse archer, riding with several spare horses so that he could keep moving for days. They shot powerful composite bows from the saddle, feigned retreats to draw enemies out of formation, and sent in heavier lancers once the enemy was broken. Armies were organized in units of tens, hundreds and thousands, and scouts and messengers kept them in touch across great distances.',
    myth: 'The Mongols are remembered as a horde that won by numbers. More often they were outnumbered: they won by speed, discipline, scouting and the siege engineers they recruited from China and Persia.',
    game: 'In the game a Mongol fights on foot like everyone else, which on campaign he almost never did; the Born in the saddle passive stands for the riding the game doesn’t model.',
    facts: [
      'A Mongol rider took several spare horses on campaign, changing mounts so that none tired.',
      'Mongol armies were organized in tens: units of 10, 100, 1,000 and 10,000 men.',
      'The Mongols’ relay of horse stations, the yam, carried messages across the empire.',
    ],
  },
  zulu: {
    who: 'The Zulu kingdom grew in southern Africa under Shaka, who ruled from about 1816 to 1828 and turned a small chiefdom into a strong state by organizing young men into age-set regiments, amabutho, that served the king. In 1879 a Zulu army destroyed a British column at Isandlwana, before Britain conquered the kingdom later that year.',
    fought: 'Zulu warriors carried a tall cowhide shield, the isihlangu, and the iklwa, a short stabbing spear, with throwing spears for the approach. Regiments attacked in the “horns of the buffalo”: the chest pinned the enemy in place while the two horns ran around its flanks to surround it.',
    myth: 'Shaka is often said to have invented the stabbing spear and the horns formation. Both may be older; what changed in his time was how hard the regiments were drilled and how they were used. Much of what is told about him comes from European traders’ accounts and later tradition, and historians still argue over it.',
    game: 'The game gives the Zulu no armor, since they wore none, and a footwork passive for regiments famous for their speed on foot.',
    facts: [
      'At Isandlwana in 1879 a Zulu army destroyed a British column, one of the worst defeats of Britain’s colonial wars.',
      'The name iklwa is said to come from the sound the spear made when it was pulled from a wound.',
      'A regiment’s shields were matched in color, so a shield showed which ibutho its owner belonged to.',
    ],
  },
  celt: {
    who: 'The Gauls were Celtic-speaking peoples of what is now France, Belgium and northern Italy. Their warriors sacked Rome around 390 BC and raided as far as Delphi in Greece in 279 BC; Julius Caesar conquered Gaul between 58 and 50 BC.',
    fought: 'Gaulish warriors fought with long iron swords made for slashing, spears and javelins, and long oval shields. The wealthiest wore mail, which the Celts may have invented: some of the oldest known mail comes from Celtic graves of the 3rd century BC. A battle could open with champions challenging each other to single combat.',
    myth: 'Greek and Roman writers told of wild Celts who charged naked. Some did, like the Gaesatae at Telamon in 225 BC, but most fought clothed, and the Romans copied Celtic mail and helmet designs for their own soldiers.',
    game: 'The game’s Celt carries the kit of a rich Gaulish warrior, with sword, mail and helmet. Most fighting men owned only a spear and a shield.',
    facts: [
      'Some of the oldest known mail shirts come from Celtic graves; the Romans copied them.',
      'Caesar’s war in Gaul turned at Alesia in 52 BC, where Vercingetorix surrendered.',
      'At Telamon in 225 BC, Polybius says, some Celtic warriors fought naked in the front rank.',
    ],
  },
  janissary: {
    who: 'The janissaries were the Ottoman sultan’s standing infantry, founded in the 1300s. For centuries they were recruited through the devshirme, a levy of Christian boys from the Balkans who were converted, trained and raised as the sultan’s servants, and who could rise to the highest offices in the empire.',
    fought: 'Janissaries took up firearms on a large scale in the 1400s, earlier than most of Europe, and their muskets helped decide battles such as Mohács in 1526. Before guns they were archers, and at close quarters they fought with the yatağan, a sword with a forward curve. They were drilled, paid and lived in barracks: a professional army at a time when most of Europe raised troops for one war at a time.',
    myth: 'The janissaries are often pictured as slaves with no say in their lives. Some Balkan families welcomed the levy as a way up, and by the 1600s the corps took in the sons of Muslims and grew into a powerful, often rebellious faction that made and unmade sultans, until Mahmud II destroyed it in 1826.',
    game: 'The game’s janissary opens with the tüfek in a duel. Their real strength was volleys from ranks of men firing together.',
    facts: [
      'A janissary company’s cooking pot was its emblem: overturning it was the sign of a mutiny.',
      'The Ottoman military band, the mehter, is often called the oldest military band in the world.',
      'Early janissaries were forbidden to marry: they lived in barracks and served only the sultan.',
    ],
  },
  rajput: {
    who: 'The Rajputs were warrior clans of northern and western India who ruled kingdoms in Rajputana, today’s Rajasthan. From the 1200s they fought the Delhi Sultanate and later the Mughals, and from the 1560s many of them served the Mughal emperors as allies and generals.',
    fought: 'Rajput nobles fought on horseback with lance, sword and shield, in mail and quilted armor, and prized close combat and personal courage over missile warfare. Their typical weapons were the khanda, a straight broad sword, and the katar, a punch-dagger gripped in the fist.',
    myth: 'The Rajputs are often remembered only as defiant enemies of the Mughals, like Maharana Pratap at Haldighati in 1576. But the Mughal army at that very battle was led by a Rajput, Man Singh of Amber, and Rajput lords fought on both sides of most of the wars of their age.',
    game: 'The game’s Rajput fights on foot with the kamān bow and a full kit of mail. In battle the Rajput nobility fought mainly from horseback, which the game doesn’t model.',
    facts: [
      'The Mughal army that fought Maharana Pratap at Haldighati in 1576 was led by a Rajput, Man Singh of Amber.',
      'The katar is gripped by a crossbar, so its blade lies in line with the forearm, for punching thrusts.',
      'Rajput forts such as Chittorgarh and Kumbhalgarh are UNESCO World Heritage Sites.',
    ],
  },
  ming: {
    who: 'The Ming dynasty drove the Mongol Yuan out of China in 1368 and ruled until 1644. Its armies manned the Great Wall against the steppe, fought Japanese-led pirates on the coast in the 1550s, and helped Korea drive out the Japanese invasions of 1592–1598.',
    fought: 'Ming armies used gunpowder on a large scale, with handguns, cannon and rockets beside crossbows, spears and swords. The general Qi Jiguang drilled his men in small mixed squads, the “mandarin duck” formation: shields in front, long multi-pronged bamboo spears to keep pirates at a distance, and spearmen and swordsmen to finish them.',
    myth: 'It’s a myth that China invented gunpowder and used it only for fireworks. Chinese armies fought with fire lances, bombs and guns centuries before Europe did, and the Ming also bought and copied Portuguese and Japanese firearms.',
    game: 'The game’s Ming soldier fights alone with crossbow, spear and sword. A Ming squad’s strength was in working together, which a duel can only stand for with their drilled accuracy.',
    facts: [
      'Most of the Great Wall that visitors see today was built or rebuilt under the Ming dynasty.',
      'Qi Jiguang armed some men with whole bamboo trunks, branches left on, to tangle pirates’ swords.',
      'From the early 1400s the Ming army had its own firearms division, the Shenjiying.',
    ],
  },
  egyptian: {
    who: 'In the New Kingdom, Egypt built an empire for the first time. After driving out the Hyksos around 1550 BC, pharaohs such as Thutmose III and Ramesses II campaigned in Canaan, Syria and Nubia with a standing army of chariots, archers and infantry.',
    fought: 'The chariot was the army’s striking force: a light two-man car carrying an archer with a powerful composite bow. Foot soldiers fought with spears, axes and the khopesh, a sickle-shaped sword, behind shields of hide on wood. Armor was rare: most men fought in linen.',
    myth: 'Ramesses II had the battle of Kadesh against the Hittites, in 1274 BC, carved on temple walls as a great victory. It was closer to a draw, and some years later the two powers signed one of the earliest peace treaties known.',
    game: 'The game’s Egyptian fights on foot. The elite of a New Kingdom army fought from chariots, which the game doesn’t have.',
    facts: [
      'After Kadesh, Egypt and the Hittites signed one of the earliest known peace treaties, around 1259 BC.',
      'The khopesh is named for the Egyptian word for an animal’s foreleg, which its curve resembles.',
      'Tutankhamun was buried with six chariots and a collection of bows.',
    ],
  },
  persian: {
    who: 'The Achaemenid Empire, founded by Cyrus the Great around 550 BC, was the largest the world had yet seen, from Egypt to the Indus. Its elite infantry were the Immortals, ten thousand strong; Herodotus says the name came from the corps being kept at that number, a new man stepping in for each one lost.',
    fought: 'Persian infantry set up a wall of wicker shields, the spara, and shot volleys of arrows over it before closing with short spears and the akinakes, a short sword. The Immortals wore scale armor under their robes, Herodotus says, and much gold.',
    myth: 'Most of what we read about the Persians was written by Greeks, their enemies, who painted them as soft and cowardly. The Persian army conquered much of the known world, and at Thermopylae it was the Immortals who were guided along a mountain path to come around behind the Greeks.',
    game: 'The game gives the Immortal a bow and the spara. How the Immortals really dressed and fought is known mainly from Greek writers and from palace reliefs at Persepolis and Susa, which may show ceremonial dress.',
    facts: [
      'Herodotus says the Immortals took their name from never numbering fewer than ten thousand.',
      'Herodotus’s praise of Persia’s royal couriers, “neither snow nor rain…”, is carved on New York’s main post office.',
      'Persian infantry fought behind a wall of wicker shields, spara, set up in front of their ranks.',
    ],
  },
  mamluk: {
    who: 'Mamluks were slave soldiers: boys bought on the Eurasian steppe and in the Caucasus, converted to Islam and trained for years as cavalry. In 1250 the Mamluks of Egypt seized power for themselves, and their sultanate ruled Egypt and Syria until the Ottoman conquest of 1517.',
    fought: 'The Mamluks were heavy horse archers trained in furūsiyya, the arts of horsemanship, archery, the lance and the sword, with drills and manuals of their own. They could shoot fast and true from the saddle, then charge with the lance or close with mace and sword.',
    myth: 'The Mongols of their age are often thought unbeatable. The Mamluks beat them at Ain Jalut in 1260 and stopped their advance on Egypt, then took the last Crusader strongholds in the Levant, ending with Acre in 1291.',
    game: 'The game’s Mamluk fights on foot with lance and bow. Furūsiyya was above all a cavalryman’s art.',
    facts: [
      'At Ain Jalut in 1260 the Mamluks beat a Mongol army: one of the Mongols’ first great defeats.',
      'Mamluk furūsiyya manuals teach archery drills, lance exercises and the care of horses in detail.',
      'Baybars, the Mamluk sultan, was born on the steppe north of the Black Sea and sold as a slave as a boy.',
    ],
  },
  landsknecht: {
    who: 'Landsknechts were German mercenary foot soldiers, first raised by the future emperor Maximilian I in the 1480s to match the Swiss pikemen. They fought for whoever paid, all over Europe, and were famous for their slashed, puffed and brightly colored clothes; Maximilian is said to have freed them from the laws that limited dress.',
    fought: 'Landsknechts fought in great blocks of pikemen, with halberdiers and handgunners. Doppelsöldner, men on double pay, took the most dangerous places in the front ranks, some of them with the two-handed sword, the zweihänder.',
    myth: 'The zweihänder was not a monster so heavy it took two men to lift: a fighting one weighed about 2 to 3.5 kg. The very heavy swords in some museums were ceremonial, carried in processions, not into battle.',
    game: 'The game’s landsknecht fights with halberd and zweihänder. In battle he stood in a pike block of thousands, and the pike, which the game gives him no part of, was its heart.',
    facts: [
      'Doppelsöldner means “double-pay man”: the front ranks of a pike block were paid twice as much.',
      'Landsknecht fashion, slashed sleeves, puffed breeches and huge feathered hats, spread to courts across Europe.',
      'Unpaid landsknechts and Spanish troops sacked Rome in 1527.',
    ],
  },
  gladiator: {
    who: 'Gladiators were professional fighters who fought in Roman arenas for a crowd. Most were slaves, prisoners of war or condemned criminals, but some were free men who signed on for money and fame. They trained in schools, ludi, run by a manager called a lanista.',
    fought: 'Gladiators fought in set pairings of types with different arms: the retiarius, with net, trident and dagger and almost no armor, against the helmeted, shielded secutor; the murmillo, with a big shield, a crested helmet and a gladius. A referee oversaw each bout, and the fights followed rules.',
    myth: 'Films show most gladiator fights ending in death, with the crowd’s thumbs down for the kill. Most bouts ended with the loser alive, since a trained gladiator was expensive, and no one knows which way the “turned thumb” (pollice verso) of the Roman sources pointed.',
    game: 'The game’s gladiator is a retiarius, with the murmillo as the alternate kit. In the arena each type fought set opponents, not anyone who came along.',
    facts: [
      'Graffiti in Pompeii says a gladiator called Celadus the Thracian made the girls sigh.',
      'Some gladiators were women: a relief from Halicarnassus shows two, called Amazon and Achillia.',
      'Romans called gladiators hordearii, “barley men”, for their diet of barley and beans.',
    ],
  },
  hussite: {
    who: 'The Hussites were followers of the Czech reformer Jan Hus, burned for heresy in 1415. When the pope and the emperor sent crusades against Bohemia, Hussite armies of peasants and townsmen defeated five of them between 1420 and 1431.',
    fought: 'Their general, Jan Žižka, built his tactics around the war wagon: carts chained together into a fort, from which crossbowmen and handgunners shot down attackers while men with flails and polearms beat off anyone who reached the wall. When the enemy was worn out, the Hussites came out of the fort and attacked.',
    myth: 'The Hussites are remembered as peasants with farm flails. They did fight with war flails, but their armies quickly became disciplined and well led, with field guns and handguns ahead of their time.',
    game: 'The game gives the Hussite a pavise and a handgun of their own. In battle they fought as a team from the wagon fort, which their passive stands for.',
    facts: [
      'The word “pistol” probably comes from píšťala, the Czech name for a Hussite handgun.',
      'Jan Žižka was blind in one eye from youth and lost the other in 1421, yet kept winning battles until 1424.',
      'Hussite armies defeated five crusades sent against them between 1420 and 1431.',
    ],
  },
  maori: {
    who: 'Toa means warrior, or brave. Māori society was organized in iwi (tribes) and hapū (sub-tribes), and war between them, over land, resources and utu, the balancing of wrongs, was common. Many hapū built fortified pā on hilltops.',
    fought: 'Warriors trained from youth in mau rākau, the art of weapons. Its heart was the taiaha, a long two-handed wooden staff-club, and the patu, a short club of wood, whalebone or greenstone made for quick strikes. They fought without armor or shields, relying on footwork and speed.',
    myth: 'The haka is often thought of only as a war dance. Haka are performed to welcome guests, to celebrate and to mourn, as well as before battle.',
    game: 'The game’s Māori toa fights hand to hand, as before muskets. In the Musket Wars of about 1807–1840, iwi who got muskets from European traders first won great advantages; the game’s Musket Wars synergy nods to that.',
    facts: [
      'A greenstone patu could be a treasured heirloom, passed down for generations.',
      'The taiaha’s tip is carved as a head with an outstretched tongue.',
      'British soldiers of the 1840s found some Māori pā, with trenches and bunkers, almost impossible to take.',
    ],
  },
  comanche: {
    who: 'The Comanche moved onto the southern Plains in the early 1700s and, mastering the horse, built a power that dominated a vast region, Comanchería, across parts of today’s Texas, New Mexico, Oklahoma and Kansas, for over a century. They raided deep into Mexico and held off Spanish, Mexican and Texan expansion until 1875.',
    fought: 'Comanche warriors were among the finest light cavalry in the world. They could hang from the side of a galloping horse, held by a loop braided into its mane, and shoot arrows from under its neck. They carried a long lance and a shield of thick buffalo hide that could turn arrows, and even a musket ball if it struck at an angle.',
    myth: 'Plains peoples are often pictured as having always ridden horses. Horses came with the Spanish, and the Comanche took them up only from the late 1600s; within a few generations some Comanche families owned hundreds.',
    game: 'The game’s Comanche fights on foot. Almost everything that made Comanche warriors formidable happened on horseback, which the game doesn’t model; their passive is a small nod to it.',
    facts: [
      'Comanche riders could drop to the side of a galloping horse and shoot from under its neck.',
      'Horses reached the southern Plains with the Spanish; the Comanche took them up in the late 1600s.',
      'A Comanche shield was layers of thick buffalo hide, hardened over fire: held at an angle, it could turn a musket ball.',
    ],
  },
  inca: {
    who: 'In less than a century, from about 1438 under Pachacuti, the Inca built the largest empire in the Americas, Tawantinsuyu, along the Andes from today’s Ecuador to Chile. Roads, storehouses and a labor tax, the mit’a, held it together. Francisco Pizarro captured the emperor Atahualpa at Cajamarca in 1532.',
    fought: 'Inca armies were levies raised through the labor tax and supplied from storehouses along the royal roads. They opened with slings, warak’a, then closed with spears, star-headed maces and clubs, wearing quilted cotton tunics and helmets of cane or wood.',
    myth: 'The fall of the Inca is often told as 168 Spaniards defeating an empire. They arrived during a civil war between Atahualpa and his brother Huáscar, after smallpox had killed the emperor before them; native allies fought on the Spanish side, and Inca resistance went on until 1572.',
    game: 'The game gives the Inca soldier a sling and a mace and the steadiness of the imperial levy. An Inca army’s real strength was its roads, stores and numbers, beyond anything a duel can show.',
    facts: [
      'The Inca road network ran for more than 30,000 km through the Andes.',
      'The Inca kept their records on knotted cords, khipu, rather than in writing.',
      'One Inca rope bridge, Q’eswachaka, is still rebuilt by hand every year.',
    ],
  },
  apache: {
    who: 'The Apache are related peoples, among them the Chiricahua, Mescalero, Jicarilla and Western Apache, whose lands, which the Spanish called Apachería, covered much of today’s Arizona, New Mexico, west Texas and northern Mexico. They resisted Spanish, Mexican and American expansion for two centuries, until Geronimo’s band surrendered in 1886.',
    fought: 'Apache warriors fought in small, highly mobile parties, using the desert’s cover, ambush and their own endurance rather than pitched battle. Boys trained hard for years before going on their first raids as apprentices, doing the camp work and learning.',
    myth: 'Hollywood made “Apache” a byword for savagery. To the Apache, raiding for horses and cattle and war to avenge their dead were different undertakings with different rules, and much of their fighting was the defense of their homeland.',
    game: 'The game gives the Apache a bow, a lance and a hide shield. By the later 1800s Apache warriors usually fought with rifles, which the game leaves out.',
    facts: [
      'In 1886 some 5,000 US soldiers were hunting Geronimo’s band of fewer than forty people.',
      'Apachería was the Spanish name for the Apache homeland, a frontier Spain never conquered.',
      'A young Apache’s first four raids were an apprenticeship: he did the camp work and learned.',
    ],
  },
  varangian: {
    who: 'The Varangian Guard was the Byzantine emperor’s bodyguard. It began around 988, when Prince Vladimir of Kiev sent 6,000 warriors to Emperor Basil II, and it recruited Scandinavians and Rus, and after 1066 many Englishmen. Its men were well paid, and trusted because, as foreigners, they had no part in palace politics.',
    fought: 'The Varangians were famous for their great two-handed axes; the Byzantine princess Anna Komnene called them the “axe-bearing barbarians”. They fought on foot as heavy infantry, in mail and helmets, and served on campaign as well as at the palace.',
    myth: 'The Varangians are often thought of as Vikings to the end. By the late 1000s many of them were Englishmen who had left home after the Norman Conquest.',
    game: 'The game’s Varangian carries the broad axe and a kite shield. A two-handed axe left no hand for the shield while it swung, so a guardsman used one or the other at a time.',
    facts: [
      'A Norseman carved runes into the marble of Hagia Sophia in Istanbul; a name, Halfdan, can still be read.',
      'Harald Hardrada served in the Varangian Guard before he became king of Norway.',
      'Anna Komnene called the Varangians the “axe-bearing barbarians”: the axe was their badge.',
    ],
  },
  shaolin: {
    who: 'The Shaolin Monastery in Henan, founded around 495, is a Buddhist temple that became famous for its fighting monks. Its monks helped the future Tang emperor Li Shimin around 621, and under the Ming they were called up against bandits and, in the 1550s, against pirates on the coast.',
    fought: 'Shaolin’s monks were known above all for the staff: Ming writers such as the general Yu Dayou and Cheng Zongyou wrote about the Shaolin staff method. They also fought with sword and spear; their bare-handed boxing grew alongside and became famous mostly after the Ming.',
    myth: 'The legend that the Indian monk Bodhidharma taught Shaolin its martial arts comes from a text of the early 1600s, a thousand years after his time. Historians see it as a later invention.',
    game: 'The game’s Shaolin monk fights unarmored with staff, broadsword and fists. Monks who went to war fought as auxiliaries in Ming armies, not in duels.',
    facts: [
      'In 1553 Shaolin monks fought Japanese-led pirates on China’s coast, as Ming officials recorded.',
      'A stele at Shaolin records that its monks helped the future Tang emperor Li Shimin around 621.',
      'Shaolin was famous for the staff long before its bare-handed boxing.',
    ],
  },
  conquistador: {
    who: 'The conquistadors were Spanish adventurers who conquered much of the Americas in the 1500s, led by men such as Hernán Cortés in Mexico (1519–1521) and Francisco Pizarro in Peru (from 1532). They were not a royal army but private companies, who paid for their own gear and expected a share of the spoils.',
    fought: 'Conquistadors brought swords of Toledo steel, crossbows and arquebuses, steel helmets, horses and war dogs. Many swapped their metal armor for quilted cotton, escaupil, copied from the Mexica, which was cooler and stopped darts and arrows.',
    myth: 'The conquest is often told as a few hundred Spaniards defeating empires with guns and horses. Native allies, such as the tens of thousands of Tlaxcalans who fought beside Cortés, and epidemics of smallpox did far more; guns were few, slow and short of powder.',
    game: 'The game’s conquistador wears the morion, a helmet that became common only after the conquests of Mexico and Peru; Cortés’s men wore older styles.',
    facts: [
      'Bernal Díaz, who fought under Cortés, wrote his eyewitness history of the conquest in his seventies.',
      'Toledo steel was so famous that, in Shakespeare’s English, “a Toledo” simply meant a sword.',
      'At the siege of Tenochtitlan, Cortés’s native allies outnumbered his Spaniards many times over.',
    ],
  },
  moro: {
    who: '“Moro” was the Spanish name for the Muslim peoples of Mindanao and the Sulu archipelago, such as the Maguindanao, Maranao and Tausug, who ruled sultanates there. For more than three centuries they resisted Spanish rule, and then fought American forces in the early 1900s.',
    fought: 'Moro warriors fought with the kris, a sword with a wavy or straight blade, the long kampilan, spears and daggers, behind the kalasag, a tall wooden shield. Wealthy men wore coats of brass plates joined with mail, and brass helmets. At sea, Moro raiding fleets ranged across Southeast Asia.',
    myth: '“Moro” began as a Spanish word for Muslims, after the Moors the Spanish had fought at home, and it was long an insult. It has since been taken up with pride: the region is now called Bangsamoro.',
    game: 'The game’s Moro fights on land. Much of Moro warfare was at sea, in fast raiding boats, which the game doesn’t have.',
    facts: [
      'A kris was often an heirloom, believed to have a spirit of its own.',
      'Sultan Kudarat of Maguindanao held off Spanish expeditions in the 1600s; a province is named after him.',
      'Some Moro armor was made of plates of carabao horn, joined by rings of mail.',
    ],
  },
  ethiopian: {
    who: 'The Ethiopian Empire, ruled from the Christian highlands, was one of the oldest states in Africa. It survived the Adal Sultanate’s invasion of the 1520s–1540s with Portuguese help, and in 1896 its army destroyed an Italian invasion at Adwa, keeping Ethiopia independent through the European scramble for Africa.',
    fought: 'Ethiopian armies were mostly light infantry and cavalry with spears, javelins and round shields of hide. Nobles carried the shotel, a sword curved almost into a half circle, and wore lion-mane headdresses and capes as marks of valor. By Adwa, many soldiers carried modern rifles.',
    myth: 'Ethiopia is sometimes said never to have been occupied. Italy invaded again and occupied it from 1936 to 1941; what Adwa won was independence through the decades when Europe divided the rest of Africa.',
    game: 'The game’s Ethiopian fights with throwing spears, ṭor and shotel, in the older way. The army that won at Adwa fought largely with rifles and artillery.',
    facts: [
      'At Adwa in 1896 Ethiopia’s army destroyed an Italian invasion and kept the country independent.',
      'The shotel’s blade curves almost into a half circle.',
      'A lion-mane headdress, the anfarro, was the mark of a warrior honored for bravery.',
    ],
  },
  joseon: {
    who: 'The Joseon dynasty ruled Korea from 1392 to 1897. Its armies faced Japanese pirates, Jurchen raiders in the north, the Japanese invasions of 1592–1598, called the Imjin War, and the Manchu invasions of 1627 and 1636.',
    fought: 'Korea valued archery above all: the military service exam, the mugwa, tested shooting on foot and from horseback. Joseon soldiers used the powerful horn bow, the gakgung, along with cannon and fire arrows, and after the Imjin War they trained squads in Ming methods, with the forked dangpa and shields.',
    myth: 'The Imjin War is remembered for Admiral Yi Sun-sin’s armored turtle ships. Only a few were built; most of his victories were won by the bigger panokseon warships and their cannon, and whether the turtle ships’ roofs were plated with iron is still debated.',
    game: 'The game’s Joseon soldier duels with bow, dangpa and sword. Korea’s strengths in the war were its navy and its guns, which the game can only point at.',
    facts: [
      'Korea’s military exam, the mugwa, tested archery on foot and from horseback.',
      'Gwak Jae-u raised volunteers against the Japanese in 1592 and fought in red: the Red-Robed General.',
      'After the Imjin War, Korea drew up the Muyejebo (1598), a training manual based on Qi Jiguang’s methods.',
    ],
  },
  agojie: {
    who: 'The Agojie were an all-woman military corps of the Kingdom of Dahomey, in today’s Benin. Formed in the 1700s, they grew to several thousand by the mid-1800s, fought in Dahomey’s wars with its neighbors, and fought France in 1890 and 1892, when the kingdom fell.',
    fought: 'The Agojie fought with muskets and with short swords and cutlasses, and were famed for close combat and assaults. They trained by storming walls of thorny acacia branches, barefoot, to harden themselves to pain.',
    myth: 'Europeans called them the Dahomey Amazons, after the women warriors of Greek myth. In Fon they were also called Mino, “our mothers”.',
    game: 'The game gives the Agojie a trade musket and a cutlass, as they carried, and the footwork and defense of a corps chosen and drilled for the assault.',
    facts: [
      'Europeans called them the Dahomey Amazons; in Fon they were also called Mino, “our mothers”.',
      'Agojie recruits trained by storming walls of thorny acacia, barefoot.',
      'Nawi, thought to be the last Agojie veteran, died in 1979, aged over 100.',
    ],
  },
  akali: {
    who: 'The Akalis, also called Nihangs, are Sikh warriors devoted to their faith, dressed in blue and always armed. They trace their order to Guru Gobind Singh, who founded the Khalsa in 1699, and fought in the Sikh wars against Mughals and Afghans and in the armies of the Sikh Empire until it fell to Britain in 1849.',
    fought: 'Akali warriors carried a striking array of weapons: chakrams, steel throwing rings worn on the tall turban, the dastar bunga, with spears, the tulwar, the katar and round shields. They were known for fearless charges and often fought as irregulars beside regular troops.',
    myth: 'The Akalis are often pictured only as wild irregulars. They were also a power in the Sikh Empire: a famous story tells how Akali Phula Singh summoned Maharaja Ranjit Singh himself to answer for his conduct, and the Maharaja accepted his punishment.',
    game: 'The game gives the Akali the chakram as a ranged weapon. Chakrams did fly, but a turban hung with steel was as much a sign of the faith as an armory.',
    facts: [
      'Akali warriors carried steel throwing rings, chakrams, on their tall turbans.',
      'The Akalis’ name comes from Akal, “the Timeless One”, a name for God.',
      'Akali Phula Singh died leading a charge at the battle of Nowshera in 1823.',
    ],
  },
  tlingit: {
    who: 'The Tlingit live in the coastal rainforests and islands of what is now southeast Alaska and British Columbia. Organized in clans and houses, they traded and fought along the coast by canoe, and in 1802 they destroyed the Russian fort at Sitka; Russia retook the site in 1804.',
    fought: 'Tlingit warriors wore armor of wooden slats or rods laced together over thick hide tunics, with carved wooden helmets and collars that covered the face up to the eyes. They fought with spears, bows, clubs and the double-ended dagger, and later with muskets traded from Europeans.',
    myth: 'Wooden armor sounds flimsy. Tlingit slat armor over layers of moose hide was strong protection against arrows and blades, and the Europeans who traded with them were impressed by it.',
    game: 'The game gives the Tlingit a passive for hardiness, after the custom of bathing in the icy sea in winter to toughen young men. In war they fought from canoes and in surprise raids, which the game doesn’t model.',
    facts: [
      'Tlingit war helmets were carved from solid wood and worn with a wooden collar up to the eyes.',
      'In 1804 K’alyáan fought the Russians at Sitka with a blacksmith’s hammer, Tlingit tradition says.',
      'Young Tlingit men bathed in the icy sea in winter to harden themselves for war.',
    ],
  },
  hawaiian: {
    who: 'Koa means warrior, or brave. Before Kamehameha I united the islands, a task finished in 1810, Hawaiʻi was divided among rival chiefs who fought frequent wars. Warriors served the aliʻi, the chiefs, and the best of them trained in lua, a fighting art of strikes, holds and bone-breaking.',
    fought: 'Hawaiian warriors fought without armor, with long spears (pololu), daggers (pāhoa), slings (maʻa) and clubs; the leiomano was a club edged with sharks’ teeth. Lua joined strikes, joint locks and throws, and chiefs went into battle in feather cloaks (ʻahu ʻula) and helmets (mahiole).',
    myth: 'Lua is sometimes thought lost. It went underground in the 1800s, when the old ways were discouraged, and a few teachers keep it alive today.',
    game: 'The game’s koa fights with the leiomano and the clinch arts of lua, which their passive stands for. Kamehameha’s wars were also fought with muskets and cannon bought from foreign ships, which the game leaves out.',
    facts: [
      'The leiomano is a wooden club edged with rows of shark teeth.',
      'A chief’s feather cloak, ʻahu ʻula, could take the feathers of tens of thousands of birds.',
      'At Nuʻuanu in 1795, Kamehameha’s army drove its enemies to the cliffs of the Pali on Oʻahu.',
    ],
  },
  highlander: {
    who: 'The Highland clans of Scotland fought in the civil wars of the 1640s and in the Jacobite risings that tried to restore the Stuart kings, the last of them crushed at Culloden in 1746. After it the British government banned Highland dress and the carrying of arms.',
    fought: 'The Highland charge was their tactic: fire a volley, drop the musket and run at the enemy with broadsword and targe, a round shield, before they could reload. It broke government armies at Killiecrankie in 1689 and Prestonpans in 1745, but failed against cannon and steady volleys at Culloden.',
    myth: 'The kilt as worn today, the small kilt, came into use in the 1700s; earlier Highlanders wore the belted plaid, a great length of cloth gathered and belted at the waist. Clan tartans as fixed patterns are largely a 19th-century fashion.',
    game: 'The game’s Highlander carries pistol, dirk, broadsword and targe. At Culloden most clansmen fought with muskets, and many had no broadsword.',
    facts: [
      'After Culloden the British government banned Highland dress for 36 years.',
      'A targe was a round wooden shield covered in leather, often studded with brass nails.',
      'The basket-hilted broadsword is often called a claymore, but the old claymore was a two-handed sword.',
    ],
  },
  haudenosaunee: {
    who: 'The Haudenosaunee, or Iroquois, are a confederacy of nations, the Mohawk, Oneida, Onondaga, Cayuga and Seneca, joined by the Tuscarora around 1722, in what is now New York and southern Ontario. Their Great Law of Peace bound the nations together, and their power shaped the colonial wars between France and Britain.',
    fought: 'Before muskets, Haudenosaunee warriors wore armor of wooden slats and carried wooden shields, and fought with bows, ball-headed war clubs and spears. Muskets made the armor useless, and by the mid-1600s they fought as skilled musketeers in small, fast-moving war parties.',
    myth: 'The Haudenosaunee are said to have inspired the US Constitution. The US Congress said so in a resolution in 1988; historians still debate how much.',
    game: 'The game gives the Haudenosaunee the slat armor and war club of the years before muskets. Joseph Brant, their champion, fought in the American Revolution with muskets and a British commission.',
    facts: [
      'Lacrosse is a Native game; the Haudenosaunee call it the Creator’s game, and it was good training for war.',
      'Wooden slat armor stopped arrows but not musket balls, so warriors gave it up in the 1600s.',
      'Joseph Brant (Thayendanegea), a Mohawk war leader, met King George III in London in 1776.',
    ],
  },
};
