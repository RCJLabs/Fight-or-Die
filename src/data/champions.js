/**
 * Champions: famous fighters you meet instead of a rival, after TFT's PvE
 * rounds and a final boss. At the loot rounds a win lets you choose a
 * relic, and a loss costs nothing. After your 10th win, the final
 * champion decides whether you're crowned.
 *
 *   warriorId  whose item pool, passive and synergies they fight with
 *   relics     their signature relic
 *
 * A champion's build is a greedy bot draft a few rounds ahead of yours
 * (lootLead, finalLead), so champions keep pace with the balance.
 */
export const CHAMPION_RULES = {
  /** Rounds where a champion takes the rival's place. */
  lootRounds: [4, 8],
  /**
   * A champion shops this many rounds ahead of the round you meet them in.
   * Drafted builds score 42% against the round-4 champion and 44% at round 8.
   */
  lootLead: 1,
  finalLead: 4,
  /**
   * The final champion carries this many relics: theirs, then war prizes.
   * Late builds max out their pools, so relics are what make a final boss:
   * with all six fight relics, drafted builds score about 34%.
   */
  finalRelics: 6,
  /** Rival bots meet the loot champions too, beat them this often and take a relic. */
  botWinChance: 0.4,
};

export const CHAMPIONS = {
  musashi: {
    id: 'musashi', name: 'Miyamoto Musashi', warriorId: 'samurai', relics: ['fight-book'],
    note: 'Japan’s most famous swordsman (c. 1584–1645). He wrote that he fought more than sixty duels without a loss, and set down his art in The Book of Five Rings shortly before he died.',
  },
  marshal: {
    id: 'marshal', name: 'William Marshal', warriorId: 'knight', relics: ['armorers-mark'],
    note: 'An English knight (c. 1146–1219) who made his name and fortune at tournaments; his biography, written soon after his death, credits him with taking 500 knights. At about seventy he led the charge at Lincoln in 1217.',
  },
  hardrada: {
    id: 'hardrada', name: 'Harald Hardrada', warriorId: 'viking', relics: ['battle-standard'],
    note: 'Harald Sigurdsson (c. 1015–1066) served in the Varangian Guard at Constantinople before he became king of Norway. He fell at Stamford Bridge in 1066 under his banner, Landøyðan, the “land-waster”.',
  },
  scaeva: {
    id: 'scaeva', name: 'Cassius Scaeva', warriorId: 'roman', relics: ['reliquary'],
    note: 'One of Caesar’s centurions, who held a fort at Dyrrhachium in 48 BC. The ancient accounts say his shield was pierced well over a hundred times.',
  },
  leonidas: {
    id: 'leonidas', name: 'Leonidas', warriorId: 'spartan', relics: ['reliquary'],
    note: 'King of Sparta, who held the pass at Thermopylae in 480 BC with a few thousand Greeks, 300 of them Spartans, and died there with his men.',
  },
  subutai: {
    id: 'subutai', name: 'Subutai', warriorId: 'mongol', relics: ['three-quivers'],
    note: 'Chinggis Khan’s leading general (c. 1175–1248), who campaigned from northern China to Hungary and beat the Hungarians at Mohi in 1241.',
  },
  shaka: {
    id: 'shaka', name: 'Shaka', warriorId: 'zulu', relics: ['battle-standard'],
    note: 'Zulu king (c. 1787–1828). Tradition credits him with the short stabbing spear, the iklwa, and the “horns of the buffalo” attack.',
  },
  vercingetorix: {
    id: 'vercingetorix', name: 'Vercingetorix', warriorId: 'celt', relics: ['battle-standard'],
    note: 'An Arvernian chief who united the Gauls against Caesar in 52 BC. He beat Caesar at Gergovia and surrendered after the siege of Alesia.',
  },
  pratap: {
    id: 'pratap', name: 'Maharana Pratap', warriorId: 'rajput', relics: ['wootz-steel'],
    note: 'Rana of Mewar (1540–1597), who fought Akbar’s Mughal army at Haldighati in 1576 and kept up the war from the hills for the rest of his life.',
  },
  qi: {
    id: 'qi', name: 'Qi Jiguang', warriorId: 'ming', relics: ['fight-book'],
    note: 'Ming general (1528–1588) who beat the wokou pirates on China’s southeast coast and wrote a training manual, the Jixiao Xinshu.',
  },
  ramesses: {
    id: 'ramesses', name: 'Ramesses II', warriorId: 'egyptian', relics: ['reliquary'],
    note: 'Pharaoh (r. 1279–1213 BC) who fought the Hittites at Kadesh in 1274 BC. His temples show him driving off the enemy almost alone; both sides claimed the battle.',
  },
  baybars: {
    id: 'baybars', name: 'Baybars', warriorId: 'mamluk', relics: ['wootz-steel'],
    note: 'A Kipchak sold as a slave who rose in the Mamluk army, fought the Mongols at Ain Jalut in 1260 and became sultan of Egypt the same year.',
  },
  frundsberg: {
    id: 'frundsberg', name: 'Georg von Frundsberg', warriorId: 'landsknecht', relics: ['armorers-mark'],
    note: 'Called the father of the Landsknechts (1473–1528), he led them for the Habsburgs at Bicocca in 1522 and Pavia in 1525.',
  },
  spartacus: {
    id: 'spartacus', name: 'Spartacus', warriorId: 'gladiator', relics: ['wootz-steel'],
    note: 'A Thracian gladiator who broke out of a training school at Capua in 73 BC with about seventy others. His slave army beat several Roman forces before Crassus destroyed it in 71 BC.',
  },
  zizka: {
    id: 'zizka', name: 'Jan Žižka', warriorId: 'hussite', relics: ['battle-standard'],
    note: 'Hussite commander (c. 1360–1424), blind in one eye and later in both, who is said never to have lost a battle. He built Hussite armies around war wagons and early handguns.',
  },
  geronimo: {
    id: 'geronimo', name: 'Geronimo', warriorId: 'apache', relics: ['fight-book'],
    note: 'Goyaałé (c. 1829–1909), a Bedonkohe Apache war leader the Mexicans called Geronimo, fought Mexican and US troops for decades before his surrender in 1886.',
  },
  quanah: {
    id: 'quanah', name: 'Quanah Parker', warriorId: 'comanche', relics: ['three-quivers'],
    note: 'A war leader of the Kwahadi Comanche, who held out on the southern plains until 1875, among the last Comanches to surrender.',
  },
};

export const CHAMPION_IDS = Object.keys(CHAMPIONS);
