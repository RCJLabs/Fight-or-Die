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
   * Drafted builds score 40% against the round-4 champion and 41–42% at round 8.
   */
  lootLead: 1,
  finalLead: 4,
  /**
   * The final champion carries this many relics: theirs, then war prizes.
   * Late builds max out their pools, so relics are what make a final boss.
   * With all six fight relics drafted builds scored 34–35%; once champions
   * drilled too (DRILL), 29%. With four, 34%.
   *
   * A champion's own `finalRelics` (1–6) overrides this, so the final is
   * about as hard whoever it is: with four each, drafted builds scored 28%
   * (Te Rauparaha, Ras Alula) to 44% (Nawi). Each relic is worth about 2.6
   * points; the counts were set from that and checked: 33–38% by champion,
   * 35% overall as before (December 2026, 2 × 60,000 fights,
   * `npm run sim -- champions --rounds 15 -n 60000`). Re-check after a
   * warrior's balance moves.
   */
  finalRelics: 4,
  /** Rival bots meet the loot champions too, beat them this often and take a relic. */
  botWinChance: 0.4,
};

export const CHAMPIONS = {
  musashi: {
    id: 'musashi', name: 'Miyamoto Musashi', warriorId: 'samurai', relics: ['fight-book'], finalRelics: 2,
    note: 'Japan’s most famous swordsman (c. 1584–1645). He wrote that he fought more than sixty duels without a loss, and set down his art in The Book of Five Rings shortly before he died.',
  },
  marshal: {
    id: 'marshal', name: 'William Marshal', warriorId: 'knight', relics: ['armorers-mark'], finalRelics: 2,
    note: 'An English knight (c. 1146–1219) who made his name and fortune at tournaments; his biography, written soon after his death, credits him with taking 500 knights. At about seventy he led the charge at Lincoln in 1217.',
  },
  hardrada: {
    id: 'hardrada', name: 'Harald Hardrada', warriorId: 'viking', relics: ['battle-standard'], finalRelics: 5,
    note: 'Harald Sigurdsson (c. 1015–1066) served in the Varangian Guard at Constantinople before he became king of Norway. He fell at Stamford Bridge in 1066 under his banner, Landøyðan, the “land-waster”.',
  },
  scaeva: {
    id: 'scaeva', name: 'Cassius Scaeva', warriorId: 'roman', relics: ['reliquary'], finalRelics: 2,
    note: 'One of Caesar’s centurions, who held a fort at Dyrrhachium in 48 BC. The ancient accounts say his shield was pierced well over a hundred times.',
  },
  leonidas: {
    id: 'leonidas', name: 'Leonidas', warriorId: 'spartan', relics: ['reliquary'],
    note: 'King of Sparta, who held the pass at Thermopylae in 480 BC with a few thousand Greeks, 300 of them Spartans, and died there with his men.',
  },
  cuauhtemoc: {
    id: 'cuauhtemoc', name: 'Cuauhtémoc', warriorId: 'aztec', relics: ['battle-standard'],
    note: 'The last Mexica ruler of Tenochtitlan. He held the city through the Spanish siege of 1521 and was taken trying to escape across the lake by canoe; Cortés had him hanged in 1525.',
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
    id: 'vercingetorix', name: 'Vercingetorix', warriorId: 'celt', relics: ['battle-standard'], finalRelics: 6,
    note: 'An Arvernian chief who united the Gauls against Caesar in 52 BC. He beat Caesar at Gergovia and surrendered after the siege of Alesia.',
  },
  hasan: {
    id: 'hasan', name: 'Hasan of Ulubat', warriorId: 'janissary', relics: ['battle-standard'],
    note: 'Ulubatlı Hasan, a janissary whom tradition makes the first Ottoman onto the walls of Constantinople on 29 May 1453. He is said to have climbed with about thirty comrades and planted a flag before he fell.',
  },
  pratap: {
    id: 'pratap', name: 'Maharana Pratap', warriorId: 'rajput', relics: ['wootz-steel'], finalRelics: 6,
    note: 'Rana of Mewar (1540–1597), who fought Akbar’s Mughal army at Haldighati in 1576 and kept up the war from the hills for the rest of his life.',
  },
  qi: {
    id: 'qi', name: 'Qi Jiguang', warriorId: 'ming', relics: ['fight-book'], finalRelics: 2,
    note: 'Ming general (1528–1588) who beat the wokou pirates on China’s southeast coast and wrote a training manual, the Jixiao Xinshu.',
  },
  ramesses: {
    id: 'ramesses', name: 'Ramesses II', warriorId: 'egyptian', relics: ['reliquary'], finalRelics: 5,
    note: 'Pharaoh (r. 1279–1213 BC) who fought the Hittites at Kadesh in 1274 BC. His temples show him driving off the enemy almost alone; both sides claimed the battle.',
  },
  hydarnes: {
    id: 'hydarnes', name: 'Hydarnes', warriorId: 'persian', relics: ['three-quivers'], finalRelics: 6,
    note: 'Commander of the Ten Thousand, the Immortals, when Xerxes invaded Greece. Herodotus says he led them over the mountain path at Thermopylae in 480 BC and came down behind Leonidas.',
  },
  baybars: {
    id: 'baybars', name: 'Baybars', warriorId: 'mamluk', relics: ['wootz-steel'], finalRelics: 3,
    note: 'A Kipchak sold as a slave who rose in the Mamluk army, fought the Mongols at Ain Jalut in 1260 and became sultan of Egypt the same year.',
  },
  frundsberg: {
    id: 'frundsberg', name: 'Georg von Frundsberg', warriorId: 'landsknecht', relics: ['armorers-mark'], finalRelics: 5,
    note: 'Called the father of the Landsknechts (1473–1528), he led them for the Habsburgs at Bicocca in 1522 and Pavia in 1525.',
  },
  spartacus: {
    id: 'spartacus', name: 'Spartacus', warriorId: 'gladiator', relics: ['wootz-steel'], finalRelics: 3,
    note: 'A Thracian gladiator who broke out of a training school at Capua in 73 BC with about seventy others. His slave army beat several Roman forces before Crassus destroyed it in 71 BC.',
  },
  zizka: {
    id: 'zizka', name: 'Jan Žižka', warriorId: 'hussite', relics: ['battle-standard'], finalRelics: 2,
    note: 'Hussite commander (c. 1360–1424), blind in one eye and later in both, who is said never to have lost a battle. He built Hussite armies around war wagons and early handguns.',
  },
  rauparaha: {
    id: 'rauparaha', name: 'Te Rauparaha', warriorId: 'maori', relics: ['fight-book'], finalRelics: 1,
    note: 'Ngāti Toa war leader (died 1849) who led his people south to Kāpiti Island in the 1820s and carried war into the South Island. He is credited with the haka Ka Mate.',
  },
  geronimo: {
    id: 'geronimo', name: 'Geronimo', warriorId: 'apache', relics: ['fight-book'], finalRelics: 5,
    note: 'Goyaałé (c. 1829–1909), a Bedonkohe Apache war leader the Mexicans called Geronimo, fought Mexican and US troops for decades before his surrender in 1886.',
  },
  quanah: {
    id: 'quanah', name: 'Quanah Parker', warriorId: 'comanche', relics: ['three-quivers'], finalRelics: 6,
    note: 'A war leader of the Kwahadi Comanche, who held out on the southern plains until 1875, among the last Comanches to surrender.',
  },
  manco: {
    id: 'manco', name: 'Manco Inca', warriorId: 'inca', relics: ['reliquary'], finalRelics: 5,
    note: 'Set up as a puppet ruler by the Spanish, Manco Inca (c. 1515–1544) rose against them in 1536 and besieged Cusco for months. He held out at Vilcabamba until Spaniards he had sheltered killed him.',
  },
  ragnvald: {
    id: 'ragnvald', name: 'Ragnvald', warriorId: 'varangian', relics: ['armorers-mark'],
    note: 'A Swede who had runes carved on a boulder at Ed, in Uppland, in the 11th century. They say he was in Greece, meaning the Byzantine Empire, as leader of the troop: most likely a captain in the Guard.',
  },
  tanzong: {
    id: 'tanzong', name: 'Tanzong', warriorId: 'shaolin', relics: ['fight-book'], finalRelics: 2,
    note: 'One of thirteen monks honored on the Shaolin stele of 728 for helping the future Emperor Taizong against Wang Shichong in 621. The stele’s list names him general-in-chief.',
  },
  bernal: {
    id: 'bernal', name: 'Bernal Díaz', warriorId: 'conquistador', relics: ['armorers-mark'], finalRelics: 2,
    note: 'Bernal Díaz del Castillo (died 1584) fought under Cortés and, in old age in Guatemala, wrote The True History of the Conquest of New Spain. By his own count he was in 119 battles.',
  },
  kudarat: {
    id: 'kudarat', name: 'Sultan Kudarat', warriorId: 'moro', relics: ['wootz-steel'],
    note: 'Sultan of Maguindanao (c. 1581–1671) who fought Spain for decades. When Governor Corcuera took his capital, Lamitan, in 1637, Kudarat was wounded, escaped into the mountains and fought on.',
  },
  alula: {
    id: 'alula', name: 'Ras Alula', warriorId: 'ethiopian', relics: ['battle-standard'], finalRelics: 1,
    note: 'Ras Alula Engida (c. 1847–1897) rose from humble birth to hold the northern frontier for Emperor Yohannes IV. At Dogali in 1887 his army destroyed an Italian column; he fought again at Adwa in 1896.',
  },
  gwak: {
    id: 'gwak', name: 'Gwak Jae-u', warriorId: 'joseon', relics: ['three-quivers'],
    note: 'A scholar (1552–1617) who raised one of the first righteous armies days after Japan invaded in 1592. He fought in a red robe, and was called the Red-Robed General.',
  },
  nawi: {
    id: 'nawi', name: 'Nawi', warriorId: 'agojie', relics: ['three-quivers'], finalRelics: 6,
    note: 'The last known veteran of Dahomey’s women soldiers, who died in 1979. In 1978 she told a Beninese historian she had fought the French in 1892.',
  },
  phula: {
    id: 'phula', name: 'Akali Phula Singh', warriorId: 'akali', relics: ['wootz-steel'],
    note: 'Leader of the Nihangs and head of the Akal Takht (1761–1823), who fought in Ranjit Singh’s wars. He was killed in battle against the Afghans at Nowshera in 1823.',
  },
  kalyaan: {
    id: 'kalyaan', name: 'K’alyáan', warriorId: 'tlingit', relics: ['armorers-mark'], finalRelics: 5,
    note: 'War leader of the Kiks.ádi at Sitka. He fought the Russians in 1802, and in 1804 led the clans against their assault and broke its right flank. His raven helmet went back to the Kiks.ádi in 2026.',
  },
  kekuhaupio: {
    id: 'kekuhaupio', name: 'Kekūhaupiʻo', warriorId: 'hawaiian', relics: ['fight-book'], finalRelics: 3,
    note: 'The warrior who taught the young Kamehameha the spear, lua and wrestling (died 1780s). In 1775 Kamehameha saved him in battle at Kalaeokaʻīlio.',
  },
  maccolla: {
    id: 'maccolla', name: 'Alasdair Mac Colla', warriorId: 'highlander', relics: ['wootz-steel'], finalRelics: 5,
    note: 'Highland soldier (c. 1610–1647) who fought for Montrose in the civil wars. Some historians credit him with the Highland charge. He was shot after surrendering in Ireland in 1647.',
  },
  brant: {
    id: 'brant', name: 'Joseph Brant', warriorId: 'haudenosaunee', relics: ['reliquary'], finalRelics: 5,
    note: 'Thayendanegea (1743–1807), Mohawk war leader who fought for Britain in the American Revolution. He also translated the Gospel of Mark into Mohawk.',
  },
};

export const CHAMPION_IDS = Object.keys(CHAMPIONS);
