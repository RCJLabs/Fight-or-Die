# Fight or Die

A loadout auto-battler with historical warriors. Pick a warrior, buy weapons, armor and training between rounds, and set tactics. Your fighter then duels a rival build on their own.

**Status: the Godot 4 client is the main version**, with Windows and Android debug builds and a web export (the same game in a browser; see [Web build](#web-build)). It has drawn and animated fighters, music, sound effects and battlefield ambience, plus unlocks, tips, achievements and the daily challenge. The plain-JS browser version in this repo is the original prototype: the same engine and rules, without those, kept as the reference engine and its tools. 34 warriors (each draft offers 10), synergies, interest, market tiers, relics, champions and bot opponents. The fight AI reads its opponent and values each option in damage (see [AI](#ai)). Multiplayer: duels between friends by build code; online runs against other players' ghosts on a zero-dependency server that checks every run by replaying it; live lobbies of up to six players; friend challenges; the daily and weekly leaderboards; and Pick the winner, a daily game of calling fights between real builds ([Online](#online), `docs/MULTIPLAYER.md`). The server runs at https://fight-or-die.fly.dev.

## Run it

No build step and no dependencies. The tools need Node 20+.

```sh
npm run serve          # http://localhost:8080 (PORT=xxxx to change)
npm test               # engine, economy, synergy and determinism tests
npm run sim -- fight --a viking --b aztec          # one fight, iconic kits, full log + breakdown
npm run sim -- matchup --a roman --b spartan       # 1000 fights, iconic kits
npm run sim -- matchup --a roman --b spartan --round 6   # bot-drafted builds from round 6
npm run sim -- drafts --rounds 3,6,9 -n 4000       # balance report from random bot drafts
npm run sim -- champions --rounds 4,8,15 -n 4000   # drafted builds against the champions
npm run sim -- bots --a smart --b greedy           # bot personalities head to head (--bots '{…}' tries BOT_RULES)
npm run sim -- achievements                        # how often bot players earn each achievement
npm run sim -- items --warrior maori               # what each item is worth: the same fights, one slot swapped
npm run sim -- horses                              # each mounted warrior's drafted builds with and without their horse
npm run sim -- duo                                 # Duo rounds: a pair's win rate with each choice of foe, and splits
npm run sim -- teams                               # team synergies (Duo): each one's worth, and dropping a bow for Shield and bow
node tools/ai-lab.js tempo                          # tempo vs tempo on identical builds
node tools/ai-lab.js duel --vs path/to/other-ai.js  # current AI vs another AI module
node tools/ai-lab.js duel --tune '{"horizon":3}'    # current AI vs itself with one knob changed
node tools/ai-lab.js oracle                         # counterfactual check of single decisions
```

The game is plain ES modules, so GitHub Pages can serve it straight from the repo root.

### Godot port

The Godot 4 (GDScript) client in `godot/` runs the same engine, ported, and has to reproduce the JS one exactly. `docs/GODOT_PORT.md` is the briefing. `npm run export:godot` writes the game data as JSON plus golden fixtures: RNG draws, derived fighters, formula values, AI decisions, full fight traces, run economy and text. `npm test` fails if they go stale after a JS change, and the Godot suite replays them:

```sh
godot --headless --path godot -s res://tests/run_golden.gd   # golden fixtures plus a UI smoke test
```

Rules change in JS first, then in the port. The music, sound effects and ambience are licensed and not in git; `godot/audio/README.md` says how to import them. Without them the game runs with synthesized effects and no music.

### Web build

The browser version of the game is the Godot client exported for the web (preset "Web": single-threaded, so no special server headers; about 80 MB: 40 MB of engine, 42 MB of game and sound).

```sh
godot --headless --path godot --export-release "Web" build/web/index.html
npm run serve          # then open http://localhost:8080/godot/build/web/
```

- It needs a web server (any static host); browsers won't run it from `file://`.
- Saves live in the browser (IndexedDB), per site.
- Browsers give the game no system fonts, so `godot/ui/fonts/DejaVuSans.ttf` backs up the game's fonts for arrows, stars and accented names (`UiTheme.SYMBOL_FONT`).
- On a phone browser the layout scales by `devicePixelRatio` like the Android app (`Main._apply_scale`), and the on-screen keyboard is on for the fight-code box.
- Checked in headless Chrome (desktop and a 915 × 412 phone viewport, touch): menu, draft, the clock catching up after time away, the end screen's Watch, achievements. Not checked in Safari or Firefox.

### Online

```sh
npm run server         # http://localhost:8787 (Node 22.13+; PORT, DB_PATH)
```

Then Online on the game's main menu: the server's address and a name. Online runs meet ghosts, other players' builds from the same round, and the server replays each run from its action log to check it (`src/engine/verify.js`); finished dailies go on the day's leaderboard. Live lobbies put up to six players in one draft on one clock, with bots in empty seats; friend challenges send your build for friends to beat; Pick the winner deals five fights a day between real builds to call; a link code plays as you on another device, and your save syncs between them. Friend duels (Duel a friend, with build codes) need no server. `docs/MULTIPLAYER.md` has the design, the API and hosting notes.

### Play the prototype from a file (OneDrive, Dropbox, a USB stick)

```sh
npm run build:single   # → dist/fight-or-die.html
```

Browsers won't load ES modules from `file://`, so this bundles everything into one self-contained HTML file: one inline script, inlined CSS, no network requests. The footer shows the commit and date it was built from. The bundler is `tools/build-single.js`, about 100 lines with no dependencies. It handles only the import/export forms this codebase uses and fails the build on anything else. A test checks that the bundled engine plays fights identically to the modules.

- Verified in Chromium from `file://` with the network off: full run, Lab, and saves surviving a reload.
- Not verified in Safari, Firefox or any phone browser.
- OneDrive's web viewer and the iOS Files/OneDrive previews show HTML rather than running it, so the file has to be opened in a real browser. Saves live in that browser only.

## Warriors

| Warrior | Passive | Starting kit | Signature synergy |
|---|---|---|---|
| Samurai | Way of horse and bow: +5% ranged accuracy, +5% defense, +10 max stamina | Katana, Tantō, Dō-maru | Bow, spear and sword (ranged weapon, polearm and main weapon all equipped) |
| Knight | Trained in harness: carried weight costs 15% less stamina and dodge | Arming sword, Spear, Heater shield, Mail coif, Mail hauberk | White harness (plate on all four locations) |
| Viking | Seafarer: +10 max stamina, better footwork (+2% dodge), +4% damage | Spear, Bearded axe, Round shield | Shield and spear (spear and round shield) |
| Legionary | Professional soldier: carried weight costs 10% less stamina and dodge | Gladius, Pilum, Scutum, Lorica hamata | Legionary kit (pilum, gladius or spatha, and scutum) |
| Spartan | Agoge: +10 max stamina, +3% defense | Dory, Xiphos, Aspis | Hoplite panoply (dory, aspis, a cuirass and a Corinthian helmet) |
| Jaguar Warrior | Taker of captives: +8% accuracy in the clinch, +4% defense | Macuahuitl, Chimalli, Ichcahuipilli | Jaguar regalia (a macuahuitl, chimalli and jaguar helmet) |
| Mongol | Born in the saddle: +5% ranged accuracy, +3 arrows, better footwork (+2% dodge) | Composite bow, Saber, Quilted deel | Bow and saber (a Mongol bow and a saber or mace) |
| Zulu | Amabutho: much better footwork (+3% dodge) | Iklwa, Isihlangu | Shield and iklwa (an iklwa or isizenze, and an isihlangu or white war shield) |
| Celt | Warrior aristocracy: +6% damage, +2% defense | Broad spear, La Tène longsword, Oval shield | Noble war gear (a La Tène or champion’s sword, oval shield and mail) |
| Janissary | Kapıkulu: +6% ranged accuracy | Turkish bow, Yatağan, Dolama coat | Fire and steel (tüfek, and a yatağan or kılıç) |
| Rajput | Born to the sword: +4% damage, +1% accuracy | Khanda, Katar, Chilta hazar masha | Khanda and dhal (a khanda or talwar, a dhal and a katar) |
| Ming Soldier | Drilled squad: +3% accuracy | Crossbow, Dāo, Cotton armor | Rattan shield and saber (a rattan shield and a dāo) |
| Egyptian | Pharaoh’s archers: +6% ranged accuracy, better footwork (+2% dodge) | Self bow, Khopesh, Hide shield | Bow and khopesh (a bow and a khopesh) |
| Persian Immortal | The Immortals: +10 max stamina, +4% defense | Composite bow, Short spear, Spara | Spara and bow (a bow, a spara and a short spear) |
| Mamluk | Furūsiyya: +2% ranged accuracy | Composite bow, Sword, Quilted jubba | Mamluk panoply (bow, a sword or dabbūs, and a kazaghand or jawshan) |
| Landsknecht | Mercenary: +10 max stamina, +3% damage | Pike, Katzbalger, Slashed doublet | Pike and shot (arquebus, and a pike or halberd) |
| Gladiator | Showman: +3% accuracy | Rete, Fuscina, Pugio | Retiarius (net, trident and dagger); Murmillo (gladius, murmillo shield and helmet) |
| Hussite | Wagon fort: +4% ranged accuracy, +5 max stamina | Crossbow, War flail, Gambeson | Pavise and gun (a pavise and a crossbow or gun) |
| Māori Toa | Taiaha footwork: better footwork (+2% dodge) | Taiaha, Patu | Taiaha and patu (a taiaha or tewhatewha, and a patu, wahaika or mere); Musket Wars (a musket and a patu, wahaika or mere) |
| Comanche | Lords of the plains: better footwork (+1% dodge) | Short bow, War club, Buffalo-hide shield | Bow and hide shield (short bow and buffalo-hide shield) |
| Inca | Imperial levy: +10 max stamina, +3% accuracy, +3% defense | Warak’a, Champi, Quilted cotton tunic | Sling and champi (warak’a sling and champi) |
| Apache | Desert endurance: +10 max stamina, better footwork (+2% dodge) | Mulberry bow, War club, Knife | Desert raider (a bow or rifle and a knife) |
| Varangian | Imperial guard: +4% damage, +3% defense | Spear, Spathion, Kite shield | Axe-bearers (broad axe, a mail shirt or klibanion, and a conical helmet) |
| Shaolin Monk | Monastic discipline: +15 max stamina, better footwork (+3% dodge) | Staff, Short staff, Shaolin boxing, Monk’s robe | Staff and fist (a staff or iron-shod staff, and Shaolin boxing) |
| Conquistador | Toledo steel: +3% damage, +1% accuracy | Sword, Rodela, Escaupil | Rodelero (a sword or Toledo blade, and a rodela) |
| Moro | Island warrior: +10 max stamina, +4% damage, better footwork (+2% dodge) | Kris, Kalasag, Padded jacket | Kris and kalasag |
| Ethiopian | Highland-bred: +10 max stamina, better footwork (+2% dodge) | Shotel, Gasha, Lämd | Shotel and gasha (a shotel, and a gasha or silver-mounted shield) |
| Joseon Soldier | Archery first: +5% ranged accuracy, +4% defense | Gakgung, Hwando, Quilted coat | Bow and trident (a gakgung or pyeonjeon, and a dangpa) |
| Agojie | Palace guard: +5% damage, +6% defense, better footwork (+4% dodge) | Trade musket, Cutlass, Tunic | Musket and cutlass (a trade musket or rifle, and a cutlass or razor) |
| Akali | Saint-soldier: +3% damage, +10 max stamina | Chakram, Tulwar, Dhal | Quoits and steel (chakram, a tulwar or khanda, and dastar bunga) |
| Tlingit | Hardened: +7% defense, +10 max stamina | War club, Double dagger, Hide tunic | War garb (slat armor and war helmet); Dagger and club (double dagger, and a war club or whalebone club) |
| Hawaiian Koa | Lua: +3% defense, better footwork (+2% dodge); in the clinch +8% accuracy and +30% throw chance | Maʻa, Leiomano, Pāhoa | Leiomano and lua (a leiomano and lua training) |
| Highlander | Highland charge: the first main-weapon blow at sword range strikes first, +20% accuracy, +30% power | Broadsword, Targe, Belted plaid | Broadsword, targe and dirk |
| Haudenosaunee | Woodland warrior: +2% accuracy, better footwork (+2% dodge) | Bow, Ball-headed club, Shield | Club, shield and slats (a ball-headed or gunstock club, shield and slat armor) |

Each warrior has 11–19 items across three tiers. Every item has a historical `note`, and the notes flag the liberties taken.

**Signature effects:** every tier-3 weapon, armor and shield has one effect of its own (`SIGNATURES` in `src/data/constants.js`), shown last on its card. Stars only make an item bigger; the effect is what makes a ★ tier-3 item worth buying over a ★★★ cheaper one (see the signature pass under Snapshot). The Spartan's bronze cuirass, the Gladiator's sica and the Tlingit's slat armor moved up to tier 3, so every warrior has some.

A tier-2 item has a smaller effect when its pool also has a tier-1 item for its slot, so a ★ tier-2 item can stand against that item at ★★★: the full tier-2 value where it needs it, about half where it already stood close. Tier-2 items with no tier-1 rival in their slot, such as most arm guards and greaves, have none: there an effect would only make their warrior stronger.

| Effect | What it does (tier 3) | Tier 3 | Tier 2 |
|---|---|---|---|
| Knockdown | A hit that does damage knocks the target down 80% of the time (the gunstock club 50%): they lose their next action. | The 18 guns, the gunstock club | Píšťala, trade musket 60%; liwi bolas 50%; kanabō, iwisa, bozdoğan, macana, pyeongon, whalebone club, Persian sling 35%; quauhololli, dabbūs, tewhatewha, wahaika, iron mace, Agojie war club, Celt sling, pīkoi 18% |
| Hold off | In hand at polearm or sword range, blows at the wielder land 14% less: its length keeps them off. | Nodachi, chángdāo, zweihänder, ssangsudo, claymore, iron-shod staff, monk's spade | Lángxiǎn, sudlice 9%; Shaolin spear 7%; pololu 5% |
| Bleed | A hit that gets through bleeds 5 more blood a turn for the rest of the fight (the Mongol's war bow 1.5). It stacks. | Two-handed macuahuitl, kılıç, cavalry saber, sica, kampilan, razor, Mongol war bow | Captured saber, barong, gorade 4; naginata, Viking sword, kopis, talwar, bagh nakh, paramērion, khanda, shark-tooth knife 2; yew bow, tlahuītōlli, Ming composite bow, pyeonjeon 1; Egyptian composite bow 0.5 |
| Sunder | A hit on armor splits it: the armor there stops 40% less of that blow and every later one. It stacks. | Isizenze, meteoric iron dagger, ṭabarzīn, Inca bronze battle axe, gurj | Dane axe, piercing axe, tomahawk, trade hatchet 25%; poleaxe, both halberds 18%; yoroi-dōshi, rondel dagger, both flanged maces, sagaris, war hammer 12% |
| Parry | +12% defense when guarding with it in hand. | Ulfberht sword, spatha, champion's sword, pata, royal khopesh | Jiàn, Toledo blade 9%; longsword 5% |
| First blow | Its first blow at sword range strikes first, with +20% accuracy, like a trained first strike but not harder. | Estoc, mere pounamu | – |
| Proof | Stops the first shot or arrow that would get through it. Proof armor was tested by shooting at it. | Tōsei-gusoku, plate cuirass, Conquistador's breastplate, char aina, slat armor | – |
| Fitted | Half its weight doesn't count. | Birka lamellar, lorica segmentata, bronze cuirass, iron lamellar, mail-and-plate shirt, jawshan, klibanion, plate-and-mail coat | Mail byrnie, zirah bagtar, Highland mail shirt 25%; half armor, Hussite and Ethiopian mail shirts 15% |
| Rank | Blows at the wearer land 3% less. | Jaguar tlahuiztli, kahu kurī, ʻahu ʻula, Ethiopian silver-mounted shield | Persian iron scale shirt 2%; leather lamellar, Ming brigandine, bronze scale coat, kazaghand, galerus, cotton armor, dujeong-gap 1% |
| Steady | Head blows don't stun the wearer. | The Persian's and the Inca's bronze helmets | Visored bascinet |
| Shield hook | The wearer's one-handed blows get past half of the opponent's shield. | Zulu white war shield | – |

## Layout

```
index.html              entry point
src/data/               everything you tune
  items/<culture>.js    item pools, one file per warrior
  items/relics.js       relics: rare items open to every warrior
  champions.js          the champions met at the loot rounds and at the end
  orders.js             battle orders: one-fight orders issued for gold
  bots.js               how rival bots shop: their gold, bank and orders
  synergies.js          set bonuses (data-driven: progress, effect, breakpoints)
  warriors.js           passives, starting/iconic kits
  arenas.js, events.js  battlefields and the events between rounds
  unlocks.js            the starting roster and what recruits the rest
  achievements.js       achievements and their thresholds
  materials.js, tactics.js, constants.js
src/engine/             pure logic, no DOM. Runs identically in Node and the browser
  rng.js                seeded PRNG: same seed, same fight
  fighter.js            build JSON → derived stats (items, passive, perks, synergies)
  formulas.js           combat math shared by resolver and AI
  ai.js                 per-tick decisions (pure: no state mutation)
  combat.js             simulateFight, plus createFight / stepFight / cloneFight for tick-level tools
  run.js                auto-battler run: shop, gold, interest, upgrades, rounds, lives
  bot.js                bot drafters and opponents (champions, ghosts, rivals); playRun for whole bot runs
  lobby.js              the warrior draft and the rivals it gives a run
  arena.js              the battlefield a fight is played on
  replay.js             fight codes and build codes (duels)
  verify.js             replays a run from its seed and action log, for the server
  builds.js             iconic and starting builds
  unlocks.js            the roster profile: wins toward recruits
  achievements.js       checks a run against the achievements
  matchup.js            N-fight aggregate: iconic kits or equal-budget drafts
  report.js             fight log text + breakdown
  describe.js           item stat strings
src/ui/                 app.js renders, engine decides; style.css
tools/sim.js            balance / debug CLI
tools/ai-lab.js         AI diagnostics: tempo matrix, head-to-head duels, decision oracle
tools/serve.js          zero-dependency static server
server/                 the online server: ghosts, run checks, daily leaderboard (node:http, node:sqlite)
tools/export-godot.js   data + golden fixtures for the Godot port
godot/                  Godot 4 client (data/ and tests/golden/ are generated from the JS engine)
  engine/               the engine, ported line for line
  ui/                   screens, widgets, fight stage, music, sound effects, ambience, tips
  tests/                golden replay and the UI smoke test
  tools/import_audio.gd copies the licensed music and sounds in (audio/ is not in git)
docs/GODOT_PORT.md      port briefing: order, determinism rules, fixture formats
docs/MULTIPLAYER.md     duels, ghosts, run checks, the leaderboard, the server
test/                   node --test
```

## How a fight works

- **Range bands:** long range → polearm range → sword range → the clinch. Fights start at long range. Each weapon has an effectiveness (0–100%) per band.
- **Simultaneous ticks:** both fighters choose an action (attack, reload, advance, retreat, guard, recover) and a weapon to hold, from the same state, without seeing the other's choice. Attacks resolve at the current range, faster weapon first, then movement. When both move in opposite directions, it becomes a footwork contest decided by mobility. Carried weight and leg wounds reduce mobility. Contests are rare (about one fight in a hundred), so footwork's main effect is dodge (below).
- **Getting inside** (`CLOSING` in `src/engine/formulas.js`):
  - A long weapon's blow that misses at polearm range leaves its point out of line. Half the time, the fighter it missed slips past it to sword range, if they'd rather fight there and weren't moving anyway.
  - A blow that lands stops 30% of rushes from sword range into the clinch.

  Without these rules, fights spent about two thirds of their time at polearm range. A fighter without a sword did about as well as one with: they ran through sword range into the clinch and used the dagger.
- **The clinch** (`CLINCH` in `src/engine/formulas.js`): shields are useless there (below), and two rules from the armored wrestling of the fight books make it worth getting into:
  - Thrusts find gaps in armor 20% more often: the dagger goes for the armpit, the visor, the groin.
  - A blow landed in the clinch throws the opponent 15% of the time: they lose their next action, as in a net. Wrestling training adds 20–40% (`takedown`), and the Clinch fighter set 15%.

  By round 6 about one drafted fight in five reaches the clinch, and 12% of the damage is done there (December 2026).
- **Damage vs. armor:** every attack is a cut, thrust or blunt blow, and each armor material stops a different share of each. Thrusts can find gaps in armor coverage. Some weapons pierce part of the armor's reduction. Besides padding, mail, lamellar, bronze and plate there is **wood**, the slat armor of the Tlingit and the Haudenosaunee: it stops 65% of a cut and 50% of a thrust, but only 25% of a blunt blow.
- **Wounds:** damage accumulates per location (head/torso/arms/legs) into wound levels 0–3.
  - Level 3 on the head or torso kills.
  - Arm wounds weaken and spoil attacks (−12% power and −8% accuracy per level). Leg wounds cost dodge (−6% per level, even in heavy armor), power (−10% per level) and footwork.
  - Level 3 on arms or legs disables the limb: a disabled leg can't step reliably or escape a clinch.
  - Wounds bleed every tick. Heavy head hits can stagger.
- **Stamina:** attacks cost 1.5× their listed stamina (`ATTACK_COST_MULT`). Attacks and movement both scale up with carried weight. Below 25 stamina you're exhausted, which hurts accuracy, power, defense and footwork. Fights are short, so only 11–12% of drafted fights push anyone into exhaustion (December 2026), and +10 max stamina is worth under 1 point of win rate.
- **Defense:**
  - **Dodge:** an unarmored fighter is 12% harder to hit. Carried weight wears that down, to nothing at 30 kg (`passiveDefense`). Training to carry it ("carried weight costs 15% less stamina and dodge") makes the weight count for less, and footwork adds to it: "better footwork" is +2% dodge (`FOOTWORK_DODGE`: 0.4 per point of `mobility`).
  - Guarding raises defense and stamina regen.
  - Attacking straight out of a guard is a **riposte**: +12% accuracy, ×1.15 power.
  - Attacking leaves you slightly more open.
  - Shields block fully against missiles and partially in melee. They're **useless in the clinch**.
  - A shield needs a one-handed weapon in hand. **Two-handed blows beat shields:** only 40% of the block counts against them, the way great axes and polearms broke shield walls.
  - Guarding with a two-handed weapon adds a +10% **parry**, which is what fighters without a shield relied on.
- **Weapon specials:**
  - The **pilum** fouls a shield it hits, disabling it for the rest of the fight.
  - **Obsidian** edges (macuahuitl), and sharks' teeth (the Hawaiian leiomano), chip on metal armor and lose power, down to a floor of 50%. They don't chip on cloth.
  - The Ethiopian **shotel** hooks round shields: only half a shield's block counts against it (`hooksShield`).
  - **Iaijutsu** gives a first-strike draw-cut.
  - **Signature effects** of tier-3 and most tier-2 gear (under Warriors): knockdowns, bleeding cuts, split armor, armor proof against the first shot, and more. The fight log and the fight screen call them out.
- **Tactics:** the player's only in-fight input. They steer the AI:
  - range preference: hold / balanced / press
  - target location
  - tempo: patient / balanced / relentless
  - **Plan B**, an optional switch: once, mid-fight, the first time a condition holds (badly hurt, well ahead, their missiles spent, exhausted), some or all of the tactics change for the rest of the fight (`TACTIC_SWITCHES` in `src/data/tactics.js`). The fight log says when it fires.

    Tactics are a small lever, and a switch is smaller still, because it acts only on the part of the fight after it fires. In paired drafted fights at round 6 (300 per warrior, both seatings), changing tempo from the start moves a warrior's win rate by about 1 point on average and up to about 4. The best switches move it by under 1 on average and up to about 2. Rival bots don't use switches.
  - **Battle orders** (`src/data/orders.js`), after Battlegrounds' tavern spells: before each fight you may issue one order, for gold, and it holds for that fight only. Changing it refunds the old one, and the fight log says what it did. You know your next rival's warrior, so you can choose for the matchup:
    - Ambush (3g): the fight opens at sword range, with no volleys first (Teutoburg, AD 9).
    - Night raid (3g): they fight with 20 less max stamina and 2% less accuracy (Târgoviște, 1462).
    - Battle fury (2g): +10% damage, −4% defense (the Gaesatae at Telamon, 225 BC).
    - Stakes (2g, ranged weapons only): +6% ranged accuracy (Agincourt, 1415).
    - Scouts (2g): +3% accuracy (Mongol scouting screens).
    - Choose the ground (1g): the fight is on open field, whatever the battlefield.

    What each is worth (`npm run sim -- orders`, 1,500 drafted pairs × 4 fights per round, the same seeds with and without): most fights are ranged against ranged, where scouts, stakes and a night raid each add 2–3 points. Orders pay more where they fit. An ambush adds 6–12 points for a build without a ranged weapon against one that has one, and battle fury and a night raid add 4–6 against an opponent without one. Choosing the ground adds 1–3 points only when the battlefield hurts you.

    Rival bots order for the matchup (see [Opponents](#run-rules)): an ambush when their build has no ranged weapon and the build you last fought with has one, battle fury or a night raid against one without, stakes behind their own bow. They issue one in 57–100% of fights from round 5, against 15–39% for the old greedy bot, which spent its gold first.
- **Determinism:** `(buildA, buildB, seed)` fully determines a fight. That's what will make replays, share links and server-side validation of async PvP possible.

## Run rules

From `RULES` in `src/engine/run.js`:

- **Gold:** start with 10. Each round pays +8, plus interest of +1 per 5 banked (max +3), plus a streak bonus as in TFT: +1 for 2–3 wins or losses in a row, +2 from 4. A draw ends a streak.
- **Shop:** 5 items, plus a relic from market tier 4. Reroll 1g.
  - **Market tier:** the market starts at tier 1, and you buy the next tier, as in Battlegrounds. Tier 2 costs 5g, tier 3 costs 8g once you reach tier 2, and tier 4 (rare goods: relics) costs 9g once you reach tier 3. Each price drops 1g every round you wait, down to 1g. Buying a tier restocks the market from it for free (a frozen shop keeps its offers). Rival bots buy at 3g and 6g, which is the old fixed pace of tier 2 at round 3 and tier 3 at round 5, and tier 4 at 5g. They also buy a tier when nothing in the shop is worth their gold, from gold above their bank.

    Every warrior pays the same for tiers, so warriors with a lot to buy give up real gear, while thin pools pay with gold they couldn't spend. Over two seeds of 20,000 drafted fights at round 9, the spread of warrior scores narrows from 4.1 to 2.8 (standard deviation). The Zulu goes from 42.9% to 46.0%, the Māori from 44.6% to 48.3%, and the Legionary from 59.2% to 56.7%. Rounds 3 and 6 barely change.
  - **Freeze:** the offers you leave stay for next round, and the empty places refill. Rerolling unfreezes.
  - **Drill** (`DRILL` in `src/data/constants.js`): 5g a level, up to 8 levels, each +2% damage and +1.5% defense for the rest of the run. It's priced to lose to gear, so it's for gold with nothing better to buy. Warriors with thin pools (few slots, cheap gear: the Zulu, the Agojie, the Comanche) hold every item at ★★★ and every training by about round 10. They used to bank 20–50g they couldn't spend, while armored pools turned theirs into ★★★ plate: at round 15 the Legionary scored 63% and the Hawaiian Koa 39.5%. Bots drill only once nothing is left to buy, from gold above their bank (`maxedOut` in `src/engine/bot.js`): thin pools reach 3–4 levels by round 12 and 6–7 by round 15, deep pools about none. Over two seeds of 20,000 drafted fights the spread of warrior scores falls from 4.8 to 3.4 points at round 12 and from 6.6 to 3.3 at round 15, and the round-15 range narrows from 39.5–63.0% to 43.8–57.3%. Rounds 3–9 barely move (spread 2.8, 1.9 and 2.3).

    The other gold sinks and fixes tried (seed `late1`, 8,000 fights a round) left the round-15 spread at 5.4–6.2, against 6.2 without them and 3.5 with the drill: a ★★★★ or ★★★★★ cap, three or four relic slots, armor penetration of 5% or 10% for every weapon, and no limb armor at all.
- **Buying:**
  - Buying an item you own upgrades it (★ to ★★★).
  - Buying into an occupied slot sells the old item for half.
  - 3 training slots and 2 relic slots.
- **Relics** (`src/data/items/relics.js`): rare items open to every warrior, like TFT's artifacts and Battlegrounds' trinkets. Six help in the fight: wootz steel (+8% damage), a reliquary (+4% defense), a fight book (+5% accuracy), a battle standard (+15 max stamina, +4% defense), a Milanese armorer's mark (+8% armor coverage) and three quivers (+3 missiles, +3% ranged accuracy). Three help the run: a war chest (interest up to +5g), plunder rights (+2g after a win) and a quartermaster (the first reroll each round is free).
  - **Masterworks:** topping a tier-2 or tier-3 item up to ★★★, by buying it or through the smith, discovers a relic, free: pick one of three, as Battlegrounds' triples do. The choice takes the market's place in the shop until you pick or skip it. Tier-1 gear earns none, because cheap triples favoured small item pools, which triple fastest. In the sims, free gear as the reward raised round 3's spread from 3.0 to 4.9 (from the tier above) or 3.4 (same tier), and relics from tier-1 triples raised it to 3.5.

    Over two seeds of 20,000 drafted fights, the round-9 spread of warrior scores stays at 2.7 (2.8 before relics), and rounds 3 and 6 don't change. The thin pools gain: the Zulu goes from 46.0% to 47.7%, the Māori from 48.3% to 51.0% and the Comanche from 47.5% to 50.0%. The Legionary edges up from 56.7% to 57.4%, and the Hussite drops from 49.6% to 46.0%. The fight relics lift their holders 1–4 points. The run relics score below their holders' average for bots, which shop one round at a time and value them low.
- **Synergies:** set bonuses. Each warrior has four generic ones and one signature. Shop cards show which synergies a purchase would switch on or take up a breakpoint (+), or drop or take down one (−).
  - **Breakpoints**, after TFT's trait tiers: eight signature sets pay part of their bonus before they're complete. Two of the jaguar regalia give +3% damage, and all three +6% damage and +3% defense. The same goes for the Samurai's bow, spear and sword, the Spartan's hoplite panoply (2 of 4), the Celt's noble war gear, the Rajput's khanda and dhal, the Persian's spara and bow, the Varangian's axe-bearers (2 of 3, +3% damage), and the Knight's white harness (3 plates of 4: carried weight costs 5% less stamina and dodge). The strongest warriors' sets have none, like TFT's unique traits. The shop shows each breakpoint (`Jaguar regalia (2)`).

    Partial sets are common early: at round 3 they're active in about 1,400 of 8,000 drafted builds. They barely move balance. Over two seeds of 20,000 drafted fights, no warrior moves more than 0.7 points, and the spread of warrior scores stays at 3.0, 2.8 and 2.8 at rounds 3, 6 and 9.
- **Battlefields:** from round 2, each fight is on a battlefield drawn from the run seed, shown in the shop before you buy (`src/data/arenas.js`). Its effects apply to both fighters:
  - Open field: none (the most common).
  - Rain: firearms misfire 20% more, −5% ranged accuracy.
  - Mud: carried weight costs 40% more stamina and dodge, worse footwork (−2% dodge).
  - Forest: −7% ranged accuracy, −8% accuracy with polearms.
  - Night: −12% ranged accuracy, −2% accuracy.
  - Desert heat: −15 max stamina, carried weight costs 30% more stamina and dodge.

  The fight AI accounts for them, but rival bots don't yet shop for them.
- **Events between rounds:** from round 2, about 2 rounds in 5 open with an event, drawn from the run seed (`src/data/events.js`). Offers wait in the shop until you take them or the round ends:
  - Travelling smith: one of your items up a star, at half the market price.
  - Old veteran: one of your culture's techniques at half price.
  - Merchant caravan: gear from the next tier up, before your market has it.
  - Spoils of war (after a win): +3g.
  - Lingering wound (after a loss): you start the next fight with a light arm or leg wound unless you pay a surgeon 3g. It bleeds like any light wound.

  Rival bots get the smith, the veteran and the caravan too, and take the good deals.
- **Winning and losing:** 10 wins completes a run; 5 losses ends it.
- **Champions** (`src/data/champions.js`), after TFT's PvE rounds and a final boss: 34 famous fighters, one for each warrior, such as Miyamoto Musashi, William Marshal, Harald Hardrada and Jan Žižka, each with a historical note. A run draws three from its seed, never of your own warrior, and the shop shows who's ahead.
  - **Loot rounds** (4 and 8): a champion takes the rival's place. Win and you choose one of three relics, free; lose or draw and nothing happens: no life, no loss, no change to your streak, no spoils or wound. Rivals keep their turn order around these rounds, and rival bots beat a loot champion 40% of the time and take a relic too.
  - **The final champion:** your 10th win brings one more shop, then the final champion. Win and you're crowned Champion; lose and the run still ends as a 10-win finish.
  - **Strength:** a champion is a greedy bot draft a round ahead of you (the final one, four), carrying their signature relic, and drilling like any bot. The final champion also carries three more fight relics, drawn from the seed (`finalRelics`), since late builds max out their pools. Drafted builds score 40% against the round-4 champion, 41–42% at round 8 and 35% against the final one. Each final champion carries their own number of relics (`finalRelics` in `src/data/champions.js`, 1 to 6), set so the final is about as hard whoever it is: 33–38% by champion (2 × 60,000 fights, December 2026). With four relics each it ranged from 28% (Te Rauparaha's Māori Toa, Ras Alula's Ethiopian) to 44% (Nawi's Agojie); a relic is worth about 2.6 points. Shaka's Zulu went from 52% to 32% once bots with nothing left to buy looked ahead (see Rival bots), and Tanzong's Shaolin Monk from 46% to 27% once they counted every signature effect. It follows the warriors' own strength late in a run, as before the drill, but the range was 22–53%: Kekūhaupiʻo's Hawaiian went from 50% to 38%. With all six fight relics, as before, the drill would have made the final 29%. Vercingetorix (34%), Gwak Jae-u, Tanzong and Shaka (36%) are the hardest loot champions at round 4.

- **Fight codes and replays** (Godot): after any fight, Copy fight code puts the fight on the clipboard as a code (`FOD-…`, about 350 characters; `src/engine/replay.js`). Watch a fight on the main menu plays a pasted code again, outside any run, and each round on the end screen has a Watch button. The code holds both builds, the seed, the battlefield, the names and any duel custom, so it plays out exactly as it did; a code from other rules (a hash of the data and AI tuning) still plays, with a warning that it may not match. `npm run sim -- replay --code FOD-…` prints the fight's full log, for checking a fight a player reports.
- **Daily challenge** (Godot): one run a day from the seed `daily:<local date>`, so everyone playing that day gets the same draft, rivals, shops and battlefields. Abandoning it uses the day's try. The title screen keeps a streak, and the end screen copies a shareable result.
- **Turn timers** (Godot): like other auto-battlers, the run runs on the clock. You have 25 s for your draft pick, the run starts 10 s after the draft, the shop stays open 60–90 s (longer in later rounds), and a fight's result moves on to the shop after 12 s. When time runs out the game moves on with the warrior you were looking at or the build you have. It keeps going when you're on another screen or the game is closed: on return, the rounds you missed are fought (a missed fight counts 30 s) and a note lists them. The clock is UI only (`godot/ui/run_clock.gd`); the fights stay deterministic.
- **Warrior draft:** a run starts with a draft of 10 warriors drawn from the whole roster. You and five bot rivals pick in a seeded random order, and each warrior goes to one seat, so a rival can take the warrior you wanted (`src/engine/lobby.js`).
- **Unlocks** (Godot; numbers in `src/data/unlocks.js`): you start with 12 warriors, the game's first wave (Samurai, Knight, Viking, Legionary, Spartan, Jaguar Warrior, Mongol, Zulu, Celt, Janissary, Rajput, Ming Soldier). To recruit one of the other 22, the rest of the first wave, the second wave (Varangian, Shaolin Monk, Conquistador, Moro) and the third (Ethiopian, Joseon Soldier, Agojie, Akali, Tlingit, Hawaiian Koa, Highlander, Haudenosaunee), beat it twice, as a rival or as a champion's warrior, over any number of runs (`src/engine/unlocks.js`). Fights the game plays while you're away count too.
  - The draft still offers warriors from the whole roster, and rivals can pick any of them. You can't pick one you haven't recruited, so a draft always offers at least six you can: one more than the rivals who might pick before you. It swaps them in without extra random draws, so with every warrior recruited the draft is the same as before.
  - The daily challenge offers every warrior, recruited or not, so everyone plays the same draft.
  - The title screen fades the warriors still to recruit and shows your progress; the fight result says how close you are; the end screen lists who the run recruited. The roster is saved apart from runs (`user://profile.json`).
- **Tips** (Godot): a short tutorial. The first time you see each screen, tips point at its controls one at a time: the draft, gold and interest, the market, tactics, the fight button, the fight controls and the result. Others wait for their first appearance: market tiers, events, champions, relics, recruiting. The turn clock stops while a tip is open. Skip tips turns them off, and the title screen can show them again (`godot/ui/tips.gd`).
- **Achievements** (Godot; `src/data/achievements.js`, checked in `src/engine/achievements.js`): 20 goals across runs, the daily included, in four groups.
  - Fights: First blood, By a hair (win with 10 blood or less), Swift (win in 2 ticks or fewer), On a roll (5 wins in a row), Champion's bane, Unscathed (beat a champion without losing blood), Twice the spoils (both loot champions in one run).
  - Runs: Ten victories, Crowned, Flawless (no losses), Last life, A day's work (finish a daily), Five banners (finish as 5 different warriors).
  - Builds: Masterwork (a ★★★ item), Matched set (4 synergies at once, which only some warriors can reach), Relic hunter (both relic slots), Rare goods (the top market tier by round 5), Treasury (30 gold).
  - Roster: New blood (recruit a warrior), Full muster (recruit them all).

  They're checked after each fight and each shop action, and saved with the roster. A gold toast and the fight result announce them; the end screen lists the run's; the title screen opens the full list.

  `npm run sim -- achievements` plays bot careers (smart bots in your seat, recruiting as they go; `playRun` in `src/engine/bot.js`) to show how hard each one is. Over 40 careers of 50 runs, the share of single runs that earn each: First blood 98%, Masterwork 96%, Relic hunter 84%, Champion's bane 62%, Swift 25%, By a hair 21%, Matched set 16%, On a roll 15%, Unscathed 15%, Twice the spoils 14%, Ten victories 12%, Treasury 6% (bots drill with what they'd have banked past 30g; 13% before the drill), Crowned 5%, Last life 6%, Flawless 0.3%. Bots never rush the market, so Rare goods is a strategy goal they don't meet; reaching tier 4 at all happens in 89% of runs. Five banners took bots a median of 32 runs and Full muster 36 (26 before the third wave; 78% of 50-run careers get there): with a champion for every warrior, any of them can be recruited by beating its champion.
- **Records** (Godot): each warrior's runs, best win count and crowns, kept in `user://records.json` beside the daily (UI only; runs from before December 2026 aren't counted). The title and draft cards show it, and the end screen notes a new best.
- **Opponents:** the five rivals from your draft, met in pick order and cycling. Each rival is one bot shopping with the same rules round after round, so a rival met again in round 6 has grown from the build you saw in round 1. Saves from before the draft meet a random bot each round.
- **Scouting** (Godot): the shop shows who you fight next (on desktop whenever nothing is selected, on a phone in the Scout pane) and the build they'll bring, as TFT lets you look at an opponent's board: gear and stars (empty slots too), training, relics, synergies, tactics and battle order, plus the champions still ahead. It's exact: rival bots shop before the round opens and know only the build you last fought with, so nothing you buy changes what you'll meet.
- **What decided a fight** (Godot): the result card adds one line on the biggest thing that went against the loser, read from the fight's events (`godot/ui/insight.gd`): armor that took damage off your blows (with its material's numbers), a shield's blocks, a missile weapon's share of the damage, blows that landed where you wore no armor, a range where your weapons were weak and theirs strong, throws in the clinch, or tiring out. After a loss it adds what would help; after a win it says what won it. Three losses in four get one.
- **Rival bots** (`src/engine/bot.js`, numbers in `src/data/bots.js`): three in four are smart, the rest buy at random. A smart bot runs an economy, as a TFT player does:
  - Through round 3 it spends freely, filling its kit. Then it banks the interest cap (15g; 25g with a war chest) and breaks the bank only for a strong buy: a weapon or armor for an empty slot, a perk, a relic. Upgrades, swaps, rerolls and market tiers wait for gold above the bank. From round 9 it spends the bank down. With nothing left to buy it drills, from gold above the bank.
  - It buys the most value for its gold, not the most value.
  - It values gear by what it adds in a fight, not by its price (`src/engine/gear-value.js`). A build's strength is the damage it deals per tick over the damage it takes, against every warrior's iconic build, with each range weighted by how much of a fight happens there (`valueBands`: 15% far, 40% polearm, 30% sword, 15% clinch, from where damage lands in drafted fights). An upgrade or swap is worth what it adds to that ratio, so a star on the main weapon counts for more than one on a coif, and it makes no swap that leaves it weaker. It won't swap to a weapon that leaves its shield nothing to pair with (any one-handed weapon will do, a dagger included), or to an item that costs it a synergy breakpoint. A swap costs the bot its price less the refund for what it replaces.
    - Signature effects: Knockdown, Bleed and Sunder count in a weapon's expected damage, Fitted and Rank in dodge. The rest (Hold off, Parry, First blow, Proof, Steady, Shield hook) multiply the build's strength by what they were measured to add in paired fights, converted at 36 points of win rate per unit of log strength, the slope of win rate on the model's strength across the other items measured (`signatureValue` in `src/data/bots.js`). Hold off at 12% is worth 8.8% more strength, Shield hook 12%, First blow 7.5%, Proof 7%, Parry 3.6%, Steady 3.5%. Drafting the same warriors against the same field of drafted opponents, bots that count them score 1.1, 1.0, 0.4 and 1.0 points more at rounds 6, 9, 12 and 15 (±0.3–0.4; the 19 warriors with such items). The Zulu, who now buy their white shield, gain 3–6 points, the Shaolin Monk 6–7 and the Māori about 3. The great swords, the pata and the Inca's bronze helmet are still left in the shop: they score 2.5–5.6 points below the ★★★ item the bot keeps instead.
    - Looking ahead: a bot with nothing left to buy, which would otherwise drill, values a swap by what the new item would add at ★★★, less the drill levels the gold for three copies would have bought (`pathGain` in `src/engine/bot.js`, `pathShare` in `src/data/bots.js`). A ★ isizenze is weaker than a ★★★ iklwa and a ★★★ one is stronger (7 points at round 15 in paired fights), so Zulu bots that kept the iklwa and drilled now switch: at round 15, 93% hold a ★★★ isizenze, from 6%. Against the same field the Zulu gain 1.5 points at round 12 and 6.8 at round 15, and all warriors 0.0, 0.1 and 0.6 at rounds 9, 12 and 15 (±0.1–0.2). Counting the ★★★ value without the drill it costs lost 0.5–0.7 points for most warriors. A bot still buying gear looks ahead the same way, but counts the drill 1.5 times over (`pathEarly`), since its gold could buy other gear: 58% of Māori hold the tewhatewha at round 9, from 41%, and score 0.4–1.4 points more at rounds 6–15, while the whole field moves −0.05 to +0.17 (±0.2).
  - The model was fitted to fights. In drafted builds at rounds 8 and 12, every pool's items for each slot were tried at ★ and ★★★ in paired fights; of the 562 pairs where one clearly won (by 5 points or more), the model ranks 501 right. Two fixes got it there. A missile shot counts in full, whatever its reload, since fights are short and a gun starts loaded: spread over its reload, as the AI's damage estimate spreads it, 28 of 90 ranged pairs ranked wrong, and Janissary bots never bought a tüfek. And a melee weapon counts 5% more for each point of speed above 8, less below (`valueSpeed`), since the faster blow lands first: slow two-handers like the Dane axe were overrated. Left out, so values can be cached per item: perks, relics, synergies, stamina and guarding. In the Godot client the per-item values ship as data (`godot/data/gear-values.json`, written by `npm run export:godot`), so a draft costs no more than before.
  - Against bots that valued gear by price, each warrior drafted both ways against the same opponents (1,500 drafts per round, both seatings): 3.3 points better at round 6, 2.4 at round 9, 1.1 at round 12 and level at round 15 (±1.0). Late in a run the price-minded bots catch up, since they swap a ★★★ cheap item for a ★ dear one and triple it, which this bot weighs against the drill or other gear the gold would buy (see Looking ahead, below). Where a ★★★ cheap item meets a ★ dearer one at round 9 and paired fights clearly favor one (43 pairs), it picks the winner 39 times; price picked it 25.
  - It issues a battle order only for the fight that's played (bots' other fights aren't simulated), picked for the matchup by the build you last fought with, which the whole lobby saw (before your first fight, by your warrior's starting kit). Reading your build instead of guessing from your warrior moves no warrior's score more than 0.9 points.

  Against the old greedy bot, which spends everything every round (`npm run sim -- bots`, mirror pairs, both seatings): 49% at round 3, 47% at round 6 while it holds 9.5g in the bank, then 56% at round 9 and 57% at round 12. Champions are still greedy drafts.

  Over two seeds of 20,000 drafted fights, the spread of warrior scores is 3.0, 2.3 and 2.8 at rounds 3, 6 and 9 (2.9, 2.6 and 2.7 with greedy bots). The banking rounds favor warriors whose strength isn't in the shop: the Knight gains about 5 points at round 6, and the Māori and Comanche lose about 4. Banked gold also buys more for deep pools when it's spent: the Legionary rose from 57.3% to 60.2% at round 9, so the Legionary kit now gives +2% accuracy, not +3%. That brings it to 58.0%, still the strongest at round 9 (the next is 54.3%), and to 53.8% at round 6 and 49.5% at round 3.

The result is recorded when the fight starts, so closing the tab mid-playback doesn't undo a loss. The header keeps the pre-fight numbers until the result is revealed.

## AI

Both fighters run the same AI (`src/engine/ai.js`); tactics are the player's only input. Each tick it does two things.

1. **Footwork.** It scores each range by expected damage dealt minus damage taken, with a small bias for the range preference. It moves only when the better range, held for about 2 ticks, outweighs the attacks it gives up walking there. Among those, a loaded gun or crossbow counts its whole shot, not its share spread over the reload (`loadedShot`), so it's fired before the fighter closes. That gain is scaled by the chance the move works: the opponent may contest it, a clinch may be hard to escape, a leg may be crippled. It's also scaled by what the move adds: an opponent already closing in brings the fight to that range anyway, so the fighter stands and shoots while they come (`meetHalfway`). Each range's score also allows, at 30% weight, for where the opponent would take the fight from there (`lookahead`): sword range isn't safe against a fighter with only a dagger, who steps from it into the clinch.
2. **Attack, guard, recover or reload,** whichever is worth most this tick, measured in damage:
   - damage dealt with each usable weapon, given the opponent's likely action
   - minus damage taken, weighted by the tempo's risk, with or without the shield depending on the weapon in hand; halved while the fighter has less blood left than the opponent (`behindRisk`), since a fight that goes the distance is decided on blood and guarding only loses later. Without it, a shield-bearer facing a stronger opponent guarded tick after tick and struck once or twice in a whole fight (0.7% of fighters in drafted fights, now 0.1%). Win rates don't move: `ai-lab duel` 50.2/50.1/50.2% at rounds 3/6/9 (±1.3), spread unchanged.
   - plus the riposte a guard sets up
   - minus stamina spent below the tempo's reserve

It predicts the opponent from which way they want to move and from their **habits**: how often they've attacked when they could. Against someone who always swings, guarding pays. Against someone who waits, it doesn't.

**Tempo** sets how much damage taken counts (risk), how much stamina to keep in hand (reserve), and how cautious the footwork is. Measured at round 6, identical builds, both seatings:

- All three tempos score 48.6–50.8% against the mixed field at rounds 3, 6 and 9.
- **Patient** beats relentless 57% with heavy builds (25 kg+) and about 58% as Knight or Legionary.
- **Relentless** beats patient 52% against heavy opponents.
- Patient guards about 27% of ticks, relentless about 16%. The fight HUD shows each fighter's action.

**How it was measured.**

| Comparison | Current AI scores |
|---|---|
| vs the phase-2 AI (same builds and tactics, 6,000 games) | 66.5% |
| vs the movement fix alone | 56.3% |

The phase-2 AI spent about 60% of ticks walking back and forth. The oracle (`tools/ai-lab.js oracle`) found that moving when it could have attacked was its main mistake. It forces each candidate action for one tick at a sampled state, then plays the fight out 40 times. Its regret numbers run high, since picking the best of five noisy estimates inflates them; the duels are the reliable measure.

## Settle the debate

"Who would actually win?" Settle the debate (the Lab: title screen, L) runs 100 to 5,000 fights between two sides (`src/engine/matchup.js` `runDebate`, ported in `godot/engine/matchup.gd`). Each side is one of:

- **Kit:** the warrior's historical loadout, every fight. This answers "who wins as history equipped them." It's lopsided on purpose (see below).
- **Drafts:** a fresh bot draft every fight, from round 3, 6 or 9. This answers "is the warrior balanced in the game." With drafts on both sides it plays the same fights as the old equal-budget mode.
- **Build:** one build from a build code (`DUEL-…`; Copy build code in the shop, or "My run's build").

It can be fought on any battlefield, the twists' Missile duel and Blood moon included. The result shows:

- the win split and a **verdict**: the leader's share of the fights someone won, with its 95% margin (±3.1 points at 1,000 even fights). A lead inside the margin is "too close to call."
- how the fights went: endings, time at each range, each side's damage by weapon and kills by weapon, and comebacks from 15+ blood behind.
- three fights to **watch** on the fight stage: each side's first win and the closest win (the winner with the least blood left).
- a **debate code** (`DEBATE-…`, `replay.js` `encodeDebate`): the sides, round, battlefield, number of fights and seed. Anyone who opens it (the Lab's "Open a debate code", or Watch a fight on the main menu) gets the same fights and the same answer. `npm run sim -- debate --code DEBATE-…` prints it from the command line.
- a **share card**: a 1200 x 630 picture of the verdict with both fighters and the debate code (`godot/ui/widgets/share_card.gd`), saved to Pictures/Fight or Die (downloaded on the web), with the code copied too. A run's end screen has one as well: the record, a square per round and the build code.
- **the tale of your run** (`godot/ui/run_tale.gd`): the end screen tells the run in a few lines in a voice from the warrior's own tradition: a Norse saga (Viking, Varangian, Celt, Highlander), annals (Legionary, Spartan, Gladiator, Immortal, Egyptian), a war tale (Samurai, Ming, Joseon, Shaolin, Mongol), a chronicle (Knight, Landsknecht, Hussite, Conquistador), a praise song (Zulu, Ethiopian, Agojie, Rajput, Akali, Moro, Mamluk, Janissary) or an oral telling (the Americas and the Pacific). It's built from the run's real moments: the first fight, the longest losing stretch or the round you were down to one life, the best winning streak, a champion, your nemesis, and how it ended. Templates only, so the same run always tells the same tale. Copy it as text, or share it as a card with your warrior.

**Collection codex:** every item you fight with is marked in the Armory: ○ fought with, ✓ won with, ★ crowned with. The header shows how much of the warrior's armory you've won with; win with all of it and the warrior gets 5 mastery XP and a gold edge in the Armory. The codex syncs with your records.

**Battle cry:** once a fight, while it plays: **Press!** (close in and keep swinging, stamina back and 10% more accuracy for 2 ticks) or **Fall back!** (give ground and guard, more stamina back and 10% harder to hit). Keys P and F. Timing is everything: pressing too early tends to backfire. The fight up to the cry is the same; it's recorded in the run and replays (fight codes) and checked by the server. Not in live lobbies.

**Warrior chronicles:** every warrior has a history page (Read the chronicle on the Warriors screen, or key C): who they were, how they really fought, their champion's true story, and the myths set against the history, with where the game takes liberties. The first chapter is open to everyone; the others open at mastery 1, 2 and 3, so playing a warrior teaches you about them. Before each fight, the VS card gives a fact about your opponent, which stays at the top of the fight log.

**Real rivalries:** when two warriors whose peoples really fought meet (the Mamluk and the Mongol, the Spartan and the Persian, the Samurai and the Joseon soldier: 26 pairs), the VS card tells the battle, who won it and what a win would make of it, and the result says whether history repeated. Each warrior's chronicle lists their battles. Win one as the side that won that day for the History repeats achievement, or as the side that lost for Rewrite history.

**Friend challenges:** Challenges on the main menu (K). Send your run's build as a six-letter code (FOD-CH-…; the message to send is copied for you); a friend pastes it, sees your warrior and gear but not your tactics, and answers with their own build. You can name the rules it's fought by: as usual or by a duel custom (Trial by combat, To first blood, Holmgang, Munus; at first your run twist's, if it brings one), and the friend sees them before answering. The server plays the fight, and only their first answer counts. Answers come to you as news on the main menu, each with Watch. Needs Online (just a name).

**Your best run, back:** in an online run, now and then (rounds 4 to 9, about one run in three) the ghost you meet is your own best crowned run, as it was in that round: "Your Knight of 12 March". Beat your own best.

**Tactics presets:** three saved tactics setups per warrior, range, target, tempo and Plan B, at the top of the shop's tactics. Tap an empty one to save what you have, a full one to switch to it; Save… replaces one.

**What would have won:** after a loss, ask, and the fight is replayed 32 times as you fought it and 32 times with each single change (another tactic, or one of the best gear swaps your market offers); the changes that win clearly more often are listed, like "Buy Kabuto (3g): 41% (was 16%)".

**Fight commentary** (`godot/ui/commentary.gd`): a line of play-by-play over the top of the stage, between the two fighters' bars, at a fight's big moments: first blood, a knockdown or a throw, a net, a head blow that rocks them, a shield split, a gap found in the armor, a shot turned by proof armor, a misfire, Plan B, running out of breath, real trouble (under 25 blood), a turnaround, and always the end (a kill, bleeding out, yielding, the crowd's verdict, points, both falling). It's picked from the fight's events before the fight plays: the weightiest moments first, never two lines within four ticks, nine at most, about two in a typical fight. Spectated fights and replays get it too. Settings turns it off.

**Vibration:** on phones (and phone browsers), heavy blows, knockdowns and deaths buzz, and the end of a fight says how it went: two taps for a win, a long buzz for a loss. Settings turns it off; it no longer depends on the sound.

**Undo and compare:** Undo (or Z) takes the last purchase back for its full price until you do anything but buy or change tactics. An offer that would replace or upgrade something lists what changes, stat by stat, in its card and its tooltip. On a phone, hold a finger on anything for its tooltip.

**Status icons:** beside each fighter's stance during a fight: bleeding (with the blood lost that tick), losing the next action, an arm or leg out of action, out of shots, exhausted. Hover one for what it does.

**Fight timeline:** under the fight, a bar marks the big blows, knockdowns and the death, with a ★ where the winner took the lead for good. Click or drag it to jump there; after the fight it replays from that point. Watching a fight for the first time, it shows only what has happened so far.

**Run contracts:** each run draws an optional goal from its seed (`src/data/contracts.js`, checked by `godot/ui/contracts.gd`): win 5 without a missile weapon, without orders or supplies, losing at most one life, or without rerolling; 4 wins in a row; or end a run of 4+ wins in the full historical kit. Met, it pays 3–5 mastery XP to that warrior when the run ends. It changes no rules.

**Alternate grips:** a few long weapons have a second way to be held up close (`grip` in the item data): the longsword half-sworded (a steered thrust into armor gaps, best in the clinch) and the poleaxe gripped short. The fighter carries both profiles and uses whichever is better at the range; the item card shows it as "Up close", and the log names it. Small in effect: about +0.7 win-rate points with a longsword. Grips tried on the estoc, zweihänder and dory didn't help and were left out.

**Build planner:** pick a target build for a warrior in the Armory (Add to plan, one item a slot). In the shop, planned offers are marked, and a line says what's still to buy and what it costs. Plans live in `user://plans.json`, apart from runs and the profile, so they change nothing in the rules or online.

**Battle supplies:** small things carried into the next fight only (`src/data/supplies.js`): a whetstone (+4% damage), a spare quiver, a rawhide shield rim, laced and checked armor, a hot meal. Each costs 1g; you can pack two, and unpacking one before the fight refunds it (`Run.buySupply`, `Run.dropSupply`, logged for the server). They're part of the build (`build.supplies`, a ninth field in fight and build codes, written only when present), so replays and the war council see them. In 3,000 paired fights of smart-drafted builds each adds about 1 to 2 points of win rate. Rival bots don't pack them yet. Three are weather gear (`arena` in the data): Oilcloth and wax for rain, Hobnailed boots for mud and Full waterskins for desert heat, packed only for a fight on that battlefield and working only there. The shop also forecasts next round's battlefield, which the run's seed has already fixed (`Arena.arena_for`).

**Spoils of war:** every second regular win (not champion rounds) offers two pieces of the beaten opponent's gear, from any culture, at half price (`Run.recordResult` with the beaten build, `spoils` in `run.js`). It shows in the market's place like a discovery: take one (it replaces what's in that slot, refunded as a sale) or skip. Half price rather than free because draft bots never fight, so they never get spoils. With smart bots taking only affordable gains, a run crowns 5.1% of the time against 5.5% without spoils (2,000 runs each: noise).

**War council** (shop, next to the scouted opponent): for 1g once a round (`Run.council`, logged for the server's check), the client plays 25 quick fights of your build against the scouted opponent on this round's battlefield and says how many you win, with its margin (about ±20 points: a hint, not a forecast). Once it sits, selecting an offer asks about it for free, on the same 25 seeds, so the two counts compare like with like. The round's real fight uses other seeds.

After a lost round the fight result says what beat you and what would help (`godot/ui/insight.gd`), and the next shop marks offers that answer it: "★ Answers last fight" (armor for where you were hit unarmored, a weapon that works at the range you lost at, one that gets through their armor, a two-handed weapon against a shield, a shield against missiles).

## Balancing workflow

1. Edit numbers in `src/data/`.
2. `npm run sim -- drafts -n 4000`
3. Read the **Δ** column: an item's score minus its own warrior's average. That separates "this item is strong" from "this warrior is winning." Roughly ±3 is noise at a few thousand fights. Past ±6 needs a look.
4. Before acting on a Δ, run `npm run sim -- items --warrior <id>`. Δ also reflects which builds carry an item: by round 9 the cheap gear still carried belongs to the weakest builds. `items` replays the same drafted fights with only one slot changed (every item for that slot, or nothing; each training perk with and without), so the difference is the item's own. The Pākē cloak once scored −16 by Δ at round 9, yet the swap showed it worth +4.9 over no torso armor, against +6.1 for the dearer kahu kurī.
5. `npm run sim -- fight --seed <seed>` to read a specific fight that looks wrong.

### Heroic levels

Beating the final champion unlocks Heroic 1; beating it at Heroic n unlocks
n + 1, up to 10 (`src/data/heroic.js`). Each level keeps the handicaps below
it and adds one. The draft screen picks the level (the daily and live
lobbies are always Normal). `npm run sim -- heroic -n 3000`, a smart bot
playing whole runs, December 2026:

| Level | Adds | Crowned | Final reached | Wins |
|---|---|---|---|---|
| 0 | | 5.5% | 12.8% | 5.0 |
| 1 | Rerolls cost 2 gold | 4.3% | 11.8% | 4.9 |
| 2 | Champions shop a round further ahead | 4.5% | 11.4% | 4.9 |
| 3 | Start with 7 gold, not 10 | 3.5% | 9.0% | 4.5 |
| 4 | Market tiers cost 2 gold more | 3.3% | 9.2% | 4.6 |
| 5 | Rival bots always shop smart | 1.9% | 4.8% | 4.1 |
| 6 | The bank pays at most 2 interest | 1.8% | 4.7% | 4.2 |
| 7 | The final champion carries a relic more | 1.7% | 4.7% | 4.2 |
| 8 | 7 gold a round, not 8 | 1.5% | 3.4% | 3.8 |
| 9 | 4 lives, not 5 | 0.8% | 1.8% | 3.1 |
| 10 | Rivals shop a round ahead of you | 0.3% | 0.8% | 2.4 |

The bot crowns far less often than people do; the drop from level to level
is the useful part. The economic handicaps (1, 4, 6) cost the bot little,
as it rerolls and saves less than a player does; the order puts the heavy
ones (lives, rivals ahead) last. Re-run after balance changes.

### Run mutators

Twists on a whole run's rules (`src/data/mutators.js`). The draft screen
picks one for your own runs; the daily challenge has one a day (from 7
December 2026; from 8 December dealt like a deck, each twist once in
every run of as many days as there are twists, never two days running;
a twist added later starts the deals over on its own first day, with it
in: Holmgang from 15 December, so 8 days a round, the Munus from 22
December, 9, and the five era drafts from 31 December, 14); live lobbies play
without. Rival bots and
champions draft under the same twist, and online runs meet ghosts from
runs with the same twist only. A twist acts through the builds, the
battlefield and the duel custom (below), which fight codes carry, so
replays and ghosts need nothing new.
`npm run sim -- mutators -n 3000`, a smart bot playing whole runs on the
same seeds, December 2026:

| Twist | Rules | Crowned | Final reached | Wins | Fight length (ticks) |
|---|---|---|---|---|---|
| none | | 5.6% | 13.5% | 5.1 | 7 |
| Blood moon | Every fight on a blood moon: wounds bleed 3× as fast | 6.4% | 14.6% | 5.2 | 6 |
| Veterans | Kit and new gear at ★★ | 7.3% | 15.2% | 5.2 | 7 |
| Unarmored | No armor in kits or shops (shields stay) | 7.2% | 14.7% | 5.1 | 5 |
| Missile duel | Start with a ranged weapon; +4 shots, +5% ranged accuracy; ranged 3× as often in the shop | 6.2% | 14.8% | 5.2 | 7 |
| Plunder | +2 gold a win, no interest | 9.7% | 22.7% | 5.9 | 7 |
| Trial by combat | Brought to 30 blood or less, a fighter yields and loses (Duel customs, below) | 6.0% | 13.9% | 5.1 | 5 |
| To first blood | An arm or leg put out of use loses the fight (Duel customs) | 5.9% | 13.6% | 5.1 | 5 |
| Holmgang | No one gives ground once the fight closes in; three shields each, split by the blows they stop (Duel customs) | 6.0% | 14.6% | 5.2 | 7 |
| Munus | Brought to 30 blood or less, a fighter appeals to the crowd: with its favor (50 or more) they are spared, and a loss spared costs no life (Duel customs) | 8.1% | 19.5% | 5.8 | 5 |

Every twist applies to the rivals too, so the shifts are small; the smart
bot gains a little from most, as greedy and random rivals use them worse.
Plunder and the Munus are the generous ones: only the player collects win
gold, and only the player has lives for the crowd to spare (runs under the
munus last 13.2 rounds, against 11.8).

### Era drafts

Five twists keep a run to one age or region (`src/data/eras.js`):

| Era | Warriors |
|---|---|
| Bronze and Iron | Egyptian, Persian Immortal, Spartan, Celt, Legionary, Gladiator |
| The Middle Ages | Viking, Varangian, Knight, Samurai, Mongol, Mamluk, Rajput, Hussite, Ming Soldier |
| The Americas | Jaguar Warrior, Inca, Conquistador, Comanche, Apache, Haudenosaunee, Tlingit |
| The Gunpowder Age | Janissary, Landsknecht, Conquistador, Ming Soldier, Shaolin Monk, Joseon Soldier, Ethiopian, Agojie, Akali, Highlander, Zulu, Moro |
| The Pacific | Māori Toa, Hawaiian Koa, Moro, Tlingit, Samurai, Joseon Soldier, Ming Soldier |

The draft offers only the era's warriors (up to the usual ten), every one
of them yours to pick, recruited or not, as in the daily. The rivals, the
fallback bots and the champions all come from the era, and a nemesis of
another age stays out of the draft. Gear needs no rule: the shop sells
only your own culture's, and spoils come from the beaten, so a Bronze and
Iron run never sees plate. Choosing an era on the draft screen draws the
draft again from the same seed; back to no twist, it is the draft before.
Online, era runs meet only ghosts of the same era, like any twist. As a
twist, an era can't be combined with another one.

`npm run sim -- drafts --rounds 3,6,9 -n 4000 --mutator era-…`: the
spread between the best and worst warrior of each era, in points, against
the full roster's:

| Roster | Round 3 | Round 6 | Round 9 | Outliers |
|---|---|---|---|---|
| All 34 | 14.2 | 19.0 | 19.3 | |
| Bronze and Iron | 11.7 | 9.7 | 9.5 | Persian 55% at round 6 |
| The Middle Ages | 7.1 | 10.9 | 19.0 | Knight 61.7%, Varangian 42.6% at round 9 |
| The Americas | 7.5 | 7.8 | 7.0 | |
| The Gunpowder Age | 8.7 | 11.4 | 10.6 | Akali 44.2% at round 6 |
| The Pacific | 11.2 | 13.6 | 9.5 | Samurai 59.4% at round 6, Hawaiian 44% at round 9 |

No era is more lopsided than the full roster; the Americas are the most
even. The knight's late plate is what stretches the Middle Ages, as it
does the full roster.

Whole runs (`npm run sim -- mutators -n 3000`, the same smart bot and
seeds as the twists table above):

| Era | Crowned | Final reached | Wins | Fight length (ticks) |
|---|---|---|---|---|
| none | 5.6% | 13.5% | 5.1 | 7 |
| Bronze and Iron | 3.5% | 10.7% | 4.8 | 8 |
| The Middle Ages | 6.1% | 13.7% | 5.1 | 7 |
| The Americas | 4.0% | 11.5% | 5.1 | 7 |
| The Gunpowder Age | 6.8% | 15.8% | 5.3 | 6 |
| The Pacific | 5.6% | 13.6% | 5.2 | 6 |

Bronze and Iron and the Americas are the hard eras: the bot reaches the
final less often there.

### Duel customs

Real dueling traditions as the rules a fight is fought by
(`src/data/customs.js`), each brought to every fight of a run by the twist
of the same name. A custom changes how a fight ends or how it is fought.
Under the first two the loser goes out alive, not dead (the result's
method `yielded` or `first blood`; the tick snapshot's `out`), and under
the munus if the crowd spares them (`missio`).

- **Trial by combat:** a fighter brought to 30 blood or less yields, and
  loses. Medieval courts let God judge a case by combat; a loser who
  yielded cried "craven". About 60% of drafted fights end in a yield, a
  little sooner than usual (5–6 ticks against 6–7), and the warriors'
  spread is as usual.
- **To first blood:** a fighter whose arm or leg is put out of use (a
  level-3 wound) loses; a wound that bad to the head or body still kills.
  About half of drafted fights end by it, in 4–5 ticks, the spread as
  usual. A serious wound (level 2) was tried first: the first good hit
  ended most fights in under 3 ticks, and the unarmored Hawaiian Koa and
  Agojie fell to 21–37%.
- **Holmgang:** no one gives ground. Once the fight has closed to a range,
  neither fighter can step back out of it, though a clinch can still be
  broken, back to sword range (the combatant's `minBand`). A fighter with
  a shield has three, used in turn: every miss with the shield in play
  lands on it, and a shield splits once the blows it has stopped (each
  counted as the weapon's heaviest attack, as hard as it would have
  landed) come to 10 for every kg it weighs; the last one gone, they fight
  on without. The Norse holmgang was a duel by law on a cloak pegged to
  the ground, with three shields each; Iceland outlawed it in the early
  1000s. The fights open at their usual range, not on the cloak: started
  at sword range with no stepping back, the clinch fighters (Tlingit,
  Hawaiian Koa) won 7 fights in 10 and the archers (Persian, Egyptian) 3
  in 10, with their bows or without (the warriors spread over 10.5 points,
  against 2.9 as usual). Opening as usual, no warrior moves more than 6
  points (Rajput +5.6, Mongol −4.7; spread 3.4), and fights run about as
  long as usual. About 4 shield bearers in 10 lose at least one shield,
  and 1 in 16 all three. Nor does a fight end at blood on the cloak, as
  in the sagas: To first blood showed that a fight ended by the first
  bleeding wound is over before anything else counts.
- **Munus:** a crowd watches, and keeps a favor for each fighter, from 0
  to 100: +1 for every point of damage they deal, +6 for every blow they
  swing at sword range or in the clinch, −10 for every step back and −5
  for every turn behind the guard. A fighter brought to 30 blood or less
  appeals for mercy. With the crowd's favor at 50 or more they are
  spared (`missio`) and go out alive, and a loss spared costs the player
  no life, though it counts as a loss; without it the crowd cries
  "Iugula!" and they die (`iugula`). A munus was a show of gladiators: a
  beaten one raised a finger to appeal, and the giver of the games
  decided, swayed by the crowd's cries of "Mitte!" (let him go) or
  "Iugula!" (kill him). Most were spared; trained fighters were costly.
  The appeal comes at the trial's line, so the fights are the trial's,
  winners and lengths alike (test/customs.test.js checks it), and the
  warriors' spread is as usual: the crowd decides only who lives. It
  spares about a third of those who appeal: 27% of fighters set to hold
  distance and be patient, 44% of those set to press and be relentless.
  A smart bot is spared 0.84 losses a run.

For the yield lines the fight AI needed no change: it weighs blood
against the opponent's, not against fixed levels. Nor for the crowd: the
munus changes no fight, only what a lost one costs, and the AI fights to
win, not to please the crowd; a player's tactics can do that. Under the holmgang it
plans only the moves it may make, so it never tries to step back past
the range the fight has closed to. The
fight screen shows the custom as a chip in the header (the rule on hover)
and under the VS, and the run's first fight opens with its history card.
On the stage a yield throws the weapon down and sinks to the knees; first
blood staggers back, hurt, the weapon lowered; a split shield throws off
splinters ("Shield split, 2 left"), and the shields left show by the
bars. Under the munus a laurel wreath by the bars shows the crowd's
favor, gold once it would spare them; the crowd's turns are called ("The
crowd roars!", "Jeers"); a fighter it spares kneels ("Missio!"), and one
it refuses kneels, then falls ("Iugula!"). A spared loss says so on the
result: "Missio: the crowd spared you. No life lost." The stage's
callouts keep clear of each other: above the fighter's own while there
is room, else beside them, out on that fighter's side. `npm run sim -- drafts --custom trial` (or `first-blood`,
`holmgang`, `munus`) measures one, and a friend challenge can be sent
under any of them (Friend challenges, under Online); `--mutator holmgang` drafts the builds under
the whole twist as well. `npm run sim -- fight --custom trial` shows one
fight.

### Last stand

A daily mode (`src/data/laststand.js`, `src/engine/laststand.js`; "Last
stand" on the Godot title screen, key E): one life against foe after foe,
with no market. Everyone has the same warrior and the same foes that day:
the warrior is dealt from the date, as a smart bot drafted to round 10. You
can change your tactics between fights. After each win you may take one of
up to three pieces of the beaten foe's gear, for free, stars and all.

Blood and wounds carry from fight to fight (fights can start short of
blood: `build.blood`, kept in fight codes). Between fights you get 30 blood
back and each wound heals a level. A draw holds the pass, but it gives no
spoils. Foe i is a round opponent drafted to round 1 + 0.75·i, up to round
16. Your score is the number of foes beaten, with 30 as an outright win.
Online, a finished stand goes to the day's board (`POST /v1/stand/:date`),
which replays it from its log and ranks by foes held, then by fewest ticks.

Numbers (`npm run sim -- stand -n 40`, 1,360 stands, taking the most
valuable spoils each time, default tactics): median 4 foes, mean 4.5,
best tenth 9+, past 10 in 6%. Fights stay close even far ahead: a round-10
build beats a round-1 foe about 93% of the time and a round-6 foe 73%. Carrying
wounds costs about 1.2 foes a stand compared with healing fully. Warriors
range from about 2.7 (Comanche) to 7.2 (Māori Toa) on average. That is why
everyone gets the same warrior each day.

### Historical battles

Six scenarios (`src/data/scenarios.js`, `src/engine/scenario.js`; in the
Godot game only, "Historical battles" on the title screen): three fights
after a real battle, as the warrior who fought it. The kit is fixed except
for a few slots where you choose (the spear or none, sword or kopis, linen
or bronze); you set tactics before each fight; nothing is bought and blood
doesn't carry over. Narration comes before each fight and at the end, with
a note on the sources and the liberties taken.

Stars: win all three (retry as often as you like; each retry is a new
seed); win every fight at the first attempt; and the battle's goal: no
spear in Thermopylae's last fight, 40+ blood left at Gqokli Hill, Patient
tempo at Hastings, holding distance at Mohi, the last fight at
Constantinople in 5 ticks or fewer, aiming at the legs on the Noche Triste.
Stars are kept per device and merged by save sync; a battle in progress is
saved.

`npm run sim -- scenarios -n 200`, December 2026: your win rate in each
fight with the default choices, and with the best picks and tactics:

| Battle | Fight 1 | Fight 2 | Fight 3 |
|---|---|---|---|
| Thermopylae | 57% → 76% | 45% → 65% | 31% → 64% |
| Gqokli Hill | 59% → 71% | 52% → 74% | 51% → 62% |
| Hastings | 57% → 77% | 57% → 74% | 53% → 71% |
| Mohi | 55% → 75% | 48% → 86% | 45% → 78% |
| Constantinople | 66% → 82% | 39% → 63% | 33% → 75% |
| La Noche Triste | 65% → 88% | 43% → 66% | 40% → 65% |

The goals cost a few points where they constrain the choice (Thermopylae's
last fight without a spear: 51%; Constantinople's 5 ticks: about half the
wins). Scenarios use the existing battlefields and no run rules, so the
rules stamp and the online server are unchanged.

### Settings and controller

Settings (title screen, S) are kept on the device, not synced
(`godot/ui/settings.gd`):

- **Colors:** colorblind-safe swaps win/loss green and red for blue and
  orange (Okabe–Ito) and gives the item tiers different brightness:
  dark bronze, pale silver, yellow gold, blue-violet relics.
- **Interface size:** 100, 115 or 130%. It scales everything, so a small
  window or phone can switch to the compact layout; phones keep at least
  440 layout units of height.
- **Motion:** reduced turns off screen shake, hit-stop, the killing blow's
  slow motion and push-in, and vibration.

A controller (`godot/ui/pad.gd`) moves focus over the buttons and cards the
mouse and touch use, so every screen works with it. D-pad or left stick
moves, A presses, B goes back (or cancels a dialog), Start is the screen's
main action (draft, fight, skip, continue). In the shop X rerolls, Y
freezes and LB/RB switch panels; in a fight X pauses and LB/RB change
speed. Focus shows as a thick accent ring and comes back to the same
place after the screen rebuilds. A click or a touch hands back to the
mouse.

### Horses

Six warriors who fought mounted can learn a horse as training (`src/data/mounts.js`): the Knight's destrier and the Mamluk's Arabian (tier 3, 6g), the Conquistador's jennet and the Samurai's Kiso horse (tier 2, 5g), and the Mongol's steppe pony and the Comanche's war pony (tier 2, 4g). It takes a training slot like any other.

- **Riding out:** a rider opens the fight mounted, harder to hit with missiles, and fights from the saddle until their horse's charge tick, which both sides know: the first for the destrier, Arabian and jennet, the second for the Kiso horse, the third for the two horse archers' ponies.
- **The charge:** on that tick they charge, covering the ground in one tick whatever the foe does, to polearm range with a polearm or sword range with a main weapon. The blow is surer (+20% with a polearm, +15% otherwise) and harder (×1.35, ×1.2), and can knock the foe down (30%, 15%). Or, if a charge isn't worth what it gives up (a horse archer's range, a wall of pikes), they get down at no cost. Then they fight on foot.
- **Bracing:** a foot fighter on guard with a polearm braces against the charge. 30% of the time the horse shies and the rider is thrown (a lost turn and 6 damage); the destrier, barded, 20%. Polearms are the answer to horses: against a foe without one, a horse is worth 12 to 30 points of win rate.
- **Not in duel customs:** the holmgang, trial by combat, first blood and the munus are fought on foot.
- **Worth** (`npm run sim -- items`, 1,500 drafted builds, points of win rate at rounds 3/6/9): destrier +11.7/+5.9/+7.4, Arabian +8.6/+6.7/+11.0, jennet +12.1/+4.3/+6.3, steppe pony +6.4/+3.2/+4.0, Kiso horse +9.2/+7.4/+7.1; the war pony, made surer and harder to hit after the first pass, +4.4 at round 6 and +7.2 at round 9. About what each rider's other training is worth.

On the stage the horse is drawn under its rider: the destrier in a caparison of the rider's color, the war pony a paint. A charge gallops in before its blow; a braced charge throws the rider; a rider who gets down sees the horse trot off.

### Duo run

You and an AI partner against a pair of bots each round, offline (`src/engine/duo.js`, `src/data/duo.js`; Duo run on the main menu).

- **The start:** six warriors are offered. You pick yours from those you've recruited, then your partner from the rest, recruited or not, since the AI plays them.
- **Your partner** is a smart bot drafting round after round from a seed of its own, like a lobby rival, so it grows from the build you saw. The shop shows its gear.
- **The pair:** the round's opponent (a champion in their rounds) and a second bot of another warrior. Before the fight you choose which of them you face, in the shop's Next opponent panel; your partner takes the other. A champion is always yours.
- **Two duels a round,** shown one after the other: yours, then your partner's, whose result card has the round's result. 2–0 wins, 0–2 loses, and a draw counts half. A split goes to the pair with more blood left: the four fighters' blood at the end, with none for a fighter killed. Equal blood is a draw.
- **The relay,** the other format, chosen in the start dialog (`DUO_RULES.relay`, `duo.js` `relay`): one duel at a time. A duel's winner stays in, with the blood and wounds it left, against the other pair's next fighter; a draw takes both out; the pair with someone standing wins the round (two or three duels). You choose who of you goes first, every round; their pair leads with its first, a champion in their rounds with a second foe behind. Against two duels for the same pairs (`npm run sim -- relay -n 1500`): the relay wins 1–3 points more often at rounds 3–12 (53–55% against 54–58%), and champions' rounds within noise (43–57% either way). Alone, a champion lost about 80% of relays, hence the second foe. Recruiting, achievements and the coach go by your own last duel, or none if your partner held without you. A live Duo lobby can be made a relay too (Relay in the lobby dialog; docs/MULTIPLAYER.md): each pair chooses its own lead, not told the other's until the round is paired.
- **One run:** the round's result is recorded as a solo run's is, so lives, wins, gold, spoils and the champions' relics are the team's. A Duo crown doesn't unlock Heroic levels.
- **Team synergies** (`src/data/teams.js`): what a pair's two builds earn together, for both partners in their duels; the other pair earns theirs too (a champion has no partner). The shop's Next opponent panel shows yours and theirs.
  - **Shield and bow:** one of you carries a shield and no ranged weapon, the other a ranged weapon: +5% block, +2% defense, +3 ammunition. Smart drafts nearly always carry both, so it means one partner giving up the bow. Doing that to earn it comes out even (+1.3, −1.1 and +0.9 points of round win rate at rounds 3, 6 and 9), before the gold it frees is spent. Earned outright it's worth +4 to +7.
  - **Hammer and anvil:** one of you carries 20 kg or more, the other 12 kg or less: +3% damage, +1% dodge. About +2 to +5 points; 11–20% of smart pairs earn it.
  - **Old allies:** warriors whose peoples fought side by side (Ming and Joseon, Spartan and Persian Immortal, Legionary and Gladiator, Viking and Varangian, Knight and Landsknecht, Mongol and Mamluk, Highlander and Haudenosaunee, each with its history and liberties noted): +2% accuracy, +1% defense, about +3.5 to +5 points. The start dialog says so when you pick a pair of them.
  - Numbers from `npm run sim -- teams -n 5000` (smart drafts against round pairs, only our pair given the bonus). Fight codes carry a build's team synergies.
- **Gifts:** one a round to your partner, from the shop's Next opponent panel: up to 10 gold, or the gear in one of your slots (it leaves your loadout at once). A gift reaches your partner at their next shop: gold at once, gear as a free pick they take or leave, keeping its stars. Your AI partner's draft takes it into the next round. In a Duo lobby only a player partner takes gifts: a bot partner's build is the same in every run of the lobby, so one run's gift can't reach it. Gifts are logged actions (`giftGold`, `giftSlot`); no balance claim is made for them yet.
- **Quick pings:** in a Duo lobby with a player partner, **Say…** in the Next opponent panel sends one of ten fixed lines (`src/data/duo.js` PINGS: "I’ll go heavy.", "I’ll keep the bow.", "Could you spare some gold?"…), no free text. Your partner sees it as a toast and under the pair's tiles; the other pairs don't.
- **Online:** a Duo lobby is a live lobby of four pairs, with friends beside you or bot partners (docs/MULTIPLAYER.md, Duo lobbies). The pairs take turns choosing the matchup.
- **The choice matters:** with the foe picked blind, a pair of smart drafts wins about 53% of rounds against round opponents; with the better of the two picks, about 78% (`npm run sim -- duo`, 1,500 rounds at rounds 3, 6 and 9). About half of rounds split 1–1 and go to blood left.

### Battle damage

Visual only (godot/ui/widgets/fight_stage.gd `_mark_hit`): every blow that
lands leaves a mark where it hit: a dent in armor that turned it, a hole
with blood where it went through, a tear in cloth where there was none.
Each blow a shield blocks cracks it, and from the third its rim is notched
(wooden shields throw chips). Wounds run, deep ones drip. The loser drops
their weapon, an archer or gunner out of shots drops the bow or gun, and
missed arrows and javelins stay stuck in the ground. The marks come from
the fight's events, so skipping a fight leaves the same ones.

### Warrior mastery

Playing a warrior earns mastery: 1 XP for each fight won and 3 for each
crown, read from the warrior's record, so runs from before mastery count
(`src/data/kits.js` MASTERY). Level 1 at 5 XP, 2 at 15, 3 at 30, 4 at 50,
5 at 80. Levels 1, 4 and 5 give badges; 2 and 5 a silver and a gold trim on
the tunic. Level 3 unlocks the warrior's alternate starting kit, the same
warrior from another era or in another role, from its own culture's gear
(Genpei archer, Republican hastatus, Murmillo…), chosen in the draft for
your own runs (the daily and live lobbies start with the usual kit). The
server replays a run with its kit. `npm run sim -- kits -n 500`, December
2026: each kit against the usual one in the same drafted fights; most
within ±5 points at rounds 1, 3 and 6. Three were tuned until they were:
the Varangian's axe alone (it was +10 at round 1 with a seax and coat),
the Janissary's knife for the yatagan (+4 to +6), and the Gladiator's
Murmillo for the Thraex (−4 to −7).

### Rivals and nemeses

Each of the five rival bots in a run has a name and a style
(`src/data/rivals.js`), shown on the draft seats and in the shop. A
quarter are Wildcards, who buy at random (the old random bots, the same
seats as before); the rest shop smart, in one of five styles:

| Style | How it shops and fights |
|---|---|
| Steady | Banks for interest and buys what's worth the gold (the plain smart bot) |
| Hoarder | Saves harder and spends late (bank from round 3, spend down from 11, 1 reroll) |
| Gambler | Never banks, rerolls 4 times a round |
| Turtle | Values armor gains 1.6×, fights patiently |
| Brawler | Values weapon gains 1.6×, presses in relentlessly |

A rival bot who beats you twice in one run becomes your nemesis (kept in
your stats, so it syncs between devices). They take a seat in your next
drafts, always the third rival you meet, with the warrior they beat you
with, shopping a round ahead of the others, and no ghost takes their
place online. Beat them to settle the score. The daily and live lobbies
have no nemesis. `npm run sim -- rivals -n 2000`, December 2026: each
style's score against a Steady rival (same warriors and seeds, ±2), and
whole runs by a smart bot:

| Style | Round 3 | Round 6 | Round 9 | Round 12 |
|---|---|---|---|---|
| Steady | 51.5% | 50.8% | 48.1% | 50.8% |
| Hoarder | 50.5% | 51.3% | 46.9% | 53.4% |
| Gambler | 51.5% | 56.0% | 46.9% | 48.0% |
| Turtle | 52.4% | 51.5% | 49.1% | 52.1% |
| Brawler | 50.2% | 51.1% | 48.8% | 49.0% |
| Wildcard | 40.0% | 40.6% | 32.5% | 28.4% |

Whole runs: 6.3% crowned without a nemesis (5.0% on the same seeds before
styles), 4.7% with one; the bot beats its nemesis 47% of the time.

### The end of a run, and the lobby playing on

The end screen (Godot, `godot/ui/screens/end.gd`) shows your warrior in
their final kit with the run's story in a line ("Out of lives in round 7:
Kit's Spartan beat you (killed)"), and a nemesis made or settled in the
run. Highlights pick three fights, each with Watch: the best win (the
crown, a champion beaten, else the closest of the last wins, by blood
left), the fight that ended the run with its decisive blow, and the foe
who beat you twice or more. Rewards gathers what the run earned: mastery
XP on a bar to the next level, the contract, a Heroic level, a new best,
recruits and achievements. Then every round, each to watch.

**The lobby plays on** (`src/engine/playon.js`): once a solo run is over,
its five rivals fight on without you. The six seats keep records like a
run's (five lives, ten wins to the final). Your seat is your run's
history, and a rival you met takes the mirror of your result. The rest
meet in the round robin live lobbies use (`server/lobbies.js`), ordered so
that your pairing is the rival you actually met; a seat whose partner is
you (a ghost or a champion took the rival's place, or your run is over),
or is done, meets a field bot. Champions' rounds change nothing. A rival
with ten wins meets the run's final champion: a win crowns them, and
either way they're done. A spared loss (the munus) keeps its life. Every
fight follows from the run's seed, so it's the same anywhere, and nothing
is sent to the server. Watch the lobby play on (L on the end screen)
catches up to your exit, then plays a round at a time: its results stay
hidden, and the table as it was, until you watch its fights or show them,
or skip to the end. Over 200 bot runs, a rival is crowned in 55 lobbies,
and a lobby lasts 15.9 rounds.

**Pick the winner** (`godot/ui/calls.gd`): while a fight's result is
hidden, you can call it: who wins, and if you like how (a kill, bleeding
out, on points, or the twist's custom's own ending: yields, first blood,
spared, iugula). A call is scored when its result shows, whether you watch
the fight or show the round, and only once. The lobby screen shows this
lobby's tally and your all-time record; the stats screen shows calls made,
right, and the best streak. Your calls are kept in your stats, so they sync
between devices. They change no run.

Online there's also a daily **Pick the winner** (title screen, P): five
fights between real players' builds from the ghost pool, the same for
everyone that day. You see each side's warrior, round and gear, call all
five and send them; the server fights them, scores your calls once, and
shows the results to watch, your days in a row and the day's callers
(`docs/MULTIPLAYER.md`). Its board has a Today tab and an All time tab.
Leaderboards moved to the title screen's footer row to make room.

In a live lobby, once you're ready and waiting for the others, the shop
lists the round's other fights (who meets whom is known before the round
is paired) for you to call. Each is scored when its fight comes in.

A live lobby's run (`docs/MULTIPLAYER.md`) has real players for rivals:
its end screen says **Watch your lobby** instead, with the players'
table and every round's fights as the server checked them, each to watch,
until the lobby is done. Rounds played before you start watching show
at once; each later one stays hidden for your calls until you show it or
watch its fights.

### Snapshot

`npm run sim -- drafts --rounds 3,6,9 -n 20000`, seeds `readme` and `readme2` averaged: each warrior's score against the other warriors (mirrors excluded). December 2026.

| | Round 3 | Round 6 | Round 9 |
|---|---|---|---|
| Samurai | 52.2% | 56.6% | 55.0% |
| Knight | 46.2% | 50.5% | 55.3% |
| Viking | 50.7% | 50.6% | 47.6% |
| Legionary | 50.5% | 50.6% | 52.0% |
| Spartan | 46.5% | 49.1% | 50.0% |
| Jaguar Warrior | 48.5% | 47.7% | 50.8% |
| Mongol | 47.1% | 45.3% | 48.7% |
| Zulu | 47.5% | 50.8% | 45.5% |
| Celt | 49.4% | 49.6% | 49.0% |
| Janissary | 47.0% | 50.5% | 49.0% |
| Rajput | 50.7% | 50.3% | 46.0% |
| Ming Soldier | 51.1% | 48.5% | 50.2% |
| Egyptian | 48.5% | 47.6% | 46.4% |
| Persian Immortal | 53.0% | 49.0% | 47.7% |
| Mamluk | 44.4% | 48.5% | 50.9% |
| Landsknecht | 48.9% | 55.4% | 50.7% |
| Gladiator | 46.5% | 45.0% | 48.8% |
| Hussite | 49.0% | 49.5% | 47.9% |
| Māori Toa | 51.5% | 53.2% | 52.7% |
| Comanche | 53.4% | 48.8% | 51.0% |
| Inca | 52.9% | 47.9% | 46.1% |
| Apache | 51.7% | 52.4% | 53.0% |
| Varangian | 50.5% | 47.8% | 47.4% |
| Shaolin Monk | 56.8% | 55.2% | 55.8% |
| Conquistador | 50.5% | 50.5% | 52.4% |
| Moro | 49.4% | 50.5% | 49.5% |
| Ethiopian | 50.0% | 49.8% | 52.2% |
| Joseon Soldier | 53.8% | 49.3% | 50.8% |
| Agojie | 51.4% | 47.6% | 46.5% |
| Akali | 46.5% | 47.8% | 48.9% |
| Tlingit | 49.6% | 50.1% | 52.2% |
| Hawaiian Koa | 49.5% | 54.6% | 50.2% |
| Highlander | 51.6% | 48.5% | 50.0% |
| Haudenosaunee | 53.5% | 50.2% | 51.0% |
| Spread (standard deviation) | 2.6 | 2.6 | 2.6 |
| Avg fight length | 7.6 ticks | 7.2 ticks | 6.8 ticks |

Each warrior's score is based on about 2,400 fights, so differences under 2 points are noise. A single 4,000-fight run gives each warrior only about 240, which is ±5. Cells of the 34×34 matrix have about 35 fights each per seed and swing ±10 between seeds. Don't tune off a single cell.

Mirror matches with iconic kits sit at 48–52% (2,000 fights each), so there's no side bias. Every targeting choice scores within 48–52% too, since leg wounds gained a dodge and power penalty (legs had been a trap at 45%), and tempo and range preference are balanced.

The Shaolin Monk (56.8%), the Joseon Soldier and the Haudenosaunee lead early. The Shaolin Monk (55.8%), the Knight and the Samurai lead at round 9. The Mamluk (44.4%), the Knight and the Akali start weakest. The Zulu (45.6%), the Rajput and the Inca are weakest at round 9. Past round 9 the drill (under Run rules) keeps most thin pools in the game: at round 15 warriors score 43.6% (the Agojie) to 56.5% (the Knight), with a spread of 3.2.

Bots that value gear by what it does in a fight (see Rival bots) widened the spread from 2.3 to 3.0 at round 9 and from 3.3 to 3.9 at round 15, December 2026. Pools whose best buys are dear gained: guns for the Samurai, the Conquistador, the Hussite and the Landsknecht (+4–5 at round 9), whose bots had held bows. The Zulu (−3 at round 9, −7 at round 15) and the Shaolin Monk (−4 and −5) lost. For the Zulu that's partly the model: it prefers the Zulu's throwing spears to its trade musket, which wins 8 points more in paired fights.

The December 2026 signature pass gave every tier-3 weapon, armor and shield an effect of its own (Signature effects, under Warriors). Each was tuned in paired fights: every tier-3 item in its own warrior's drafted builds at rounds 9 and 12, 800 builds per warrior per round, against drafted opponents, with the item at ★ with and without its effect, at ★★★, and each lower-tier item for the slot at ★★★. Averaged over each effect's items, the effect adds 1.2–4.0 points, and a ★ tier-3 item scores within 2.5 points of the best ★★★ lower-tier item, except two. The plate armors with Proof score 7.9 points above it, as they did by 5 without the effect, and the Zulu's white shield (Shield hook) 4.4 above. The first cut fell short or overshot:
- Bleed at 1 a turn added nothing: fights last about 7 ticks, and the first damaging hit lands around tick 2. At 5 it adds 2.4 points. The AI had counted a bleeding cut as 4 turns of bleeding, so it chased bleeding cuts it should have left: in Moro builds the kampilan's bleeding cost it 8 points. Counted as 1 turn, it gains 2.
- Hold off began as a chance that a hit at polearm range stopped the opponent stepping in. Drafted builds fight at polearm range with the polearm, so it never fired for four of the five great swords: opponents stepped in while one was in hand about once in six fights. It's now defense while the weapon is in hand, +3.0 points.
- Sunder began as coverage lost for later blows. Few fights hit the same spot twice, so it added 0.1 points at 15% and 0.5 at 35%. Cutting the armor's stopping power from the blow that splits it adds 1.5.
- Proof stopped the first blow of any kind and added 4.6 points to armor that already led its slot. It now stops only shot and arrows, which is what proof armor was tested against: +2.4.
- First blow gave a trained first strike's +30% power too. The mere pounamu's first blow to the head often killed outright, and the Māori rose about 6 points at rounds 9–15. Without the power it adds 2.6.
- Knockdown 35% → 80% (+1.5 points; guns seldom fire more than twice), Parry 8% → 12% (+1.3), Rank 4% → 3% (+3.1).

Over two seeds of 20,000 drafted fights per round, the spread of warrior scores went from 3.0 to 2.7 at round 9 and from 3.9 to 3.7 at round 15 (2.8, 2.2 and 3.5 at rounds 3, 6 and 12, from 2.8, 2.0 and 3.4). Pools that had trailed late gained: at round 15 the Haudenosaunee +4.1, the Tlingit +3.9, the Māori +3.2 and the Hawaiian Koa +2.5, and the Samurai, who has three tier-3 items, +2.9. The old late leaders lost: the Moro −3.9, the Ming Soldier −3.0 and the Hussite −2.6. The Zulu stayed last late (39.6% at round 15).

Two bot fixes followed (see Rival bots): bots count every signature effect, and a bot with nothing left to buy looks past the shop to what an item would be worth at ★★★. Over the same seeds the Zulu went from 44.5% to 45.6% at round 9, from 43.1% to 45.5% at round 12 and from 39.6% to 49.9% at round 15. The Shaolin Monk, whose bots now carry the iron-shod staff (Hold off) in every draft rather than a third of them, went from 46.8/48.1/45.5% to 53.7/54.3/53.9% at rounds 9, 12 and 15. The spread went from 2.7 to 2.5 at round 9 and from 3.7 to 3.2 at round 15 (2.8, 2.4 and 3.5 at rounds 3, 6 and 12, from 2.8, 2.2 and 3.5).

Then a pass on the known gaps (December 2026):
- **The Knight and the Legionary scaled steeply**, the Knight from the weakest warrior at round 3 (43.9%) to the strongest at round 12 (58.0%), the Legionary from 46.0% to 57.6%, both on tier-3 body armor. The Knight now starts with a spear in place of the bollock dagger, so it has a weapon at polearm range from the first fight, and the Legionary with a pilum in place of the pugio, which gives it its Legionary kit synergy from the start, as the Zulu and the Shaolin Monk have theirs. Plate and the lorica segmentata cost 8g, from 7g. The Knight now scores 47.7/51.2/55.3/57.5/55.9% at rounds 3, 6, 9, 12 and 15 (from 43.9/50.2/54.3/58.0/55.5%), the Legionary 51.5/52.1/52.2/55.3/54.7% (from 46.0/48.8/51.9/57.6/53.3%). A pilum alone, with the segmentata at 7g, made the Legionary stronger at every round on one seed; plate at 9g trimmed the Knight little more.
- **Bots that had tripled a cheap item didn't swap it** for a dearer one that would win once tripled. Now they look ahead (see Rival bots): 58% of Māori hold the tewhatewha at round 9, from 41%.
- **Main weapons were the weakest weapon slot.** Measured again (drafted builds with and without each slot, 150 per warrior and round), a main weapon is now worth 9.9, 8.6, 6.5 and 8.0 points over none at rounds 3, 6, 9 and 12. That's level with missile weapons (8–11) and body armor (8), below long weapons (11–16) and shields (14–18). Daggers are worth least (3–5): the clinch is 11–14% of a fight, and a main weapon fights there too.
- **The bots' gear model** was measured again: see Known gaps.

The spread went from 2.8 to 2.5 at round 3 and from 3.5 to 3.2 at round 12 (2.4, 2.6 and 3.3 at rounds 6, 9 and 15, from 2.4, 2.5 and 3.2), and the range at round 3 from 43.9–57.4% to 45.6–57.0%.

Then the two weakest pools late (December 2026). The Persian Immortal's passive was mostly +10 max stamina, which is worth under a point; it now gives +4% defense, from +2%. The Celt's mail shirt was the worst mail in the game, 80% coverage for 5g against 85% for 4g for the Roman mail that Varro says came from the Gauls; it's now 85% for 4g, and the Celt's passive adds +2% defense to its +6% damage. The Persian went from 51.4/45.8/45.5/45.2/44.8% to 53.3/48.5/47.2/47.5/46.0% at rounds 3, 6, 9, 12 and 15, and the Celt from 45.6/47.3/47.2/42.5/43.5% to 49.3/48.9/49.6/44.6/46.8%. Better mail alone lifted the Celt only late, and the defense alone only early. A ranged-accuracy passive for the Persian lifted round 3 most. The spread fell at every round, to 2.4, 2.3, 2.5, 3.0 and 3.1.

Then tier-2 effects (December 2026). A ★ tier-2 item was worth 2.7 points less on average than the best ★★★ tier-1 item for its slot, and 14 of 69 were more than 5 points behind, so tier 2 was seldom an upgrade. Tier-2 items whose pool has a tier-1 item for their slot now carry a signature effect too, smaller than tier 3's: the full tier-2 value where the item needs it to stand against that item, about half where it already stood within 2.5 points (Signature effects, under Warriors). Measured as for tier 3, the gap fell to 1.5 points: 48 of 69 items are within 2.5 points (37 before) and 10 are more than 5 behind.
- The other 33 tier-2 items, such as most arm guards and greaves, have no tier-1 rival. With an effect on every tier-2 item, the spread went from 3.0 to 3.9 at round 12: the Highlander, whose bots held exactly the same gear as before, rose 7 points on the effects of its axe, bonnet and mail. On an item with no cheaper rival an effect only buffs its warrior, so those 33 have none.
- Even an 18% knockdown on the Māori's tewhatewha tipped their bots onto it, and a ★★★ tewhatewha beat a ★★★ taiaha by 8 points. Its blow went from 29 to 27, which put the Māori back where they were (53.2% over rounds 6–12, from 53.0%).
- The thraex's parmula, a small shield 13 points behind the scutum whatever its effect, became a 2g tier-1 item. The Persian's sling went from 50% to 55% accuracy, level with the Persian bow.
- Stronger ★★★ tier-2 items raised the bar for tier 3. Hold off went from 12% to 14% and sunder from 30% to 40%, and 45 of 63 tier-3 items are within 2.5 points of the best ★★★ lower-tier item (51 before).

Over two seeds of 20,000 drafted fights per round the spread went from 2.4/2.3/2.5/3.0/3.1 to 2.6/2.6/2.6/3.2/3.2 at rounds 3, 6, 9, 12 and 15. The Inca, the Agojie and the Celt, whose tier-2 items are few or weak, fell about a point late; champions and achievements barely moved.

The December 2026 item pass (`sim items`, then this snapshot) changed nine items: duds of weak warriors, and the best armor of the two strongest late. It took the round-9 spread from 3.0 to 2.5 points and its range from 45.4–58.1% to 45.9–55.6%; rounds 3 and 6 barely moved:
- Flintlocks reload in one tick, not two (Zulu trade musket, Māori musket, Comanche trade rifle). The AI now fires them before closing: the Zulu's musket went from +0.6 to +3.1 points over no missile weapon at round 9, the Comanche's rifle from +4.9 to +9.3. Zulu +2.4 at round 9, Comanche +2.6.
- Hussite hákovnice, braced on its hook: accuracy 52% → 58%. Hussite +2.1 at round 9.
- Inca Chaski runner, which had been worth +0.5: more footwork and +2% defense. Inca +1.3 to +1.8 at every round.
- Celt Gaesatae: −2% defense, not −5%. Celt +2.1 at round 9.
- Apache lance: one-handed, so it pairs with the hide shield (it had scored below no long weapon).
- Lorica segmentata coverage 75% → 70% and plate cuirass 95% → 90%: Legionary −2.5, Knight −1.3 at round 9.

Tried and dropped:
- Mail that counts the padded coat under it (thrust and blunt protection at least padding's). It mostly lifted the Knight, already strong late, by 1–2 points.
- +20% clinch accuracy for the six wrestling perks (from +12%). The Zulu, who have none, fell 2.5 points at round 9; the drafted Knight's edge over them went from 55% to 63%.

The December 2026 swords pass changed the fight model (Getting inside, under How a fight works), then retuned eleven items. Main weapons had been the weakest gear slot. Measured on 4,400 drafted builds per round (200 per warrior, with and without the slot, both seatings):
- A build's main weapon was worth +2.7, +1.8 and +1.8 points over none at rounds 3, 6 and 9, and scored below nothing for 9, 8 and 11 of the 22 warriors. It's now worth +6.5, +4.4 and +3.3, and below nothing for 4, 5 and 8.
- At round 6, fights spend 45% of their ticks at polearm range and 37% at sword range, against 64% and 19%. Their length barely changed.

The new rules moved warriors. They favoured close fighters and warriors without a dagger (Zulu, Hussite, Comanche, Inca, Apache) and cost those who hold polearm range (Egyptian, Celt, Viking, Spartan, Rajput); the spread rose to 3.5, 3.4 and 3.1. The retune brought it to 2.8, 2.5 and 2.5 (3.4, 2.4 and 2.5 before the pass):
- Zulu: iklwa 24 → 22 thrust, 14 → 13 cut; Close-order drill +13% defense and +5% block → +9% and +4%.
- Apache: hide shield block 15% → 13%; War leader +10% damage and +6% defense → +7% and +5%.
- Egyptian: shield block 17% → 19%; Medjay scout gains +3% defense.
- Celt: shield block 19% → 21%; Single combat +10% → +13% damage.
- Viking Shield drill +5% → +7% block, Rajput dhal 17% → 19%, Spartan aspis 18% → 20%.

The Egyptian gained most (+3.3 at round 9), then the Hussite (+3.8 at round 6) and the Comanche (+3.5 at round 6); the Viking lost 2.8 at round 3.

Tried and dropped:
- Stronger swords (+20% power): the main weapon's worth didn't rise, because fights didn't reach sword range.
- Long weapons weaker at sword range: main weapons were worth less, not more.
- Stopping half of all rushes, not 30%: main weapons +8.0, +5.9 and +4.6, but daggers fell to +1.5 and the spread rose to 3.9, 3.8 and 3.3.
- AI changes (counting the stop when planning a rush; costing the attacks a move gives up more fairly): no difference in `ai-lab duel`.

The AI then learned to look a step ahead (`lookahead`, under AI). The swords pass had left main weapons below nothing for 4, 5 and 8 warriors, the Rajput's worst (−5, −6 and −11). A Rajput without a sword scored 56% at round 3, against 50% with one. The sword itself helped him: if the opponent's AI was kept from seeing it, he scored 59%. What hurt was the threat. Opponents who saw the sword kept to polearm range, while opponents who didn't stepped in to sword range, where he clinched them with the katar. Each range's score now allows for where the opponent would take the fight from there:
- In `ai-lab duel` it beats the old AI 50.8% at round 3 and 50.7% at round 9 (12,000 games each, ±0.9).
- A build's main weapon is worth +7.8, +6.6 and +6.0 points over none, below nothing for 1, 3 and 2 warriors. The Rajput's is worth +1.4, +1.1 and +1.4.
- The clinch shrinks to 2–4% of ticks, and daggers are worth 0.4–2.6 points.
- It cost the Janissary, the Gladiator and the Jaguar Warrior 2–3 points and gave the Hussite 3. Retuned: Acemi oğlan schooling +3% → +5% accuracy (Janissary); Murmillo shield block 20% → 22% and Crowd favorite +8% → +10% damage (Gladiator); Chimalli block 15% → 17% and Flower-war veteran +5% → +7% defense (Jaguar Warrior); pavise block 24% → 23% and Žižka’s discipline +5% → +4% accuracy (Hussite). Spread 3.1, 2.4 and 2.6, against 2.8, 2.5 and 2.5 before.

Tried and dropped:
- Lookahead at 50% weight: 51.0%, 50.6% and 51.0% against the old AI, but it moved warriors more (spread 3.8, 3.1 and 3.5) and left daggers worth 0–1.5.
- Allowing only for the opponent's step from the range you stand at, not from every range: 47.8–49.6% against the old AI at full weight.

The December 2026 price pass came with fairer swaps for bots (see Rival bots). They had counted a ★★ item at 1.6 times its price and paid full price for a swap, refund aside, so they seldom traded up. Counted fairly, they traded into dear items that turned out to be worth no more than cheap ones. `sim items` for every warrior at rounds 3, 6 and 9 (1,500 drafted builds each) found them twice: 21 items at first, then seven more once bots traded up more readily. Fixed if worth at least 1.5 points less, late, than a cheaper item for the same slot:
- Stronger: captured saber (Apache; also 4g → 3g); bronze battle axe, liwi bolas (also 4g → 3g) and macana (Inca); jiàn, lángxiǎn and chángdāo (Ming Soldier); two-handed macuahuitl (Jaguar Warrior); píšťala (Hussite); ṭabarzīn (Mamluk), which now also counts for the Mamluk panoply; nodachi (also 6g → 5g) and tanegashima (Samurai); kopis (Spartan); pata (Rajput); kılıç (Janissary); spatha (Legionary); tomahawk (Comanche); saber (Mongol; also 4g → 3g); zweihänder (Landsknecht; also 7g → 5g).
- Cheaper: mail byrnie 4g → 3g, Hussite mail shirt 5g → 3g, zirah bagtar 5g → 3g, iron lamellar 6g → 5g, leather lamellar 4g → 3g, mail-and-plate shirt 6g → 3g, Persian iron scale shirt 5g → 3g, yatağan 4g → 3g, sagaris 4g → 3g, tlahuītōlli 4g → 3g, toradar 7g → 6g. Mail and lamellar beat padding mostly against cuts and weigh more, so they're priced as the sidegrades they are.
- The Inca rose most, so the champi went from 27 to 25 blunt and Warachikuy from +4% to +3% accuracy.

Still over the line, and seldom held by bots: the mail byrnie, the mail-and-plate shirt and the Knight's longsword (2.0–3.2 points), and since the missiles pass the macana (below).

Two-handers in shield pools had been worth 9–14 points less than the cheaper one-hander: the Inca's macana, the Jaguar Warrior's two-handed macuahuitl and the Ming Soldier's chángdāo. Taking one and dropping the shield is a mistake that no stats fix: in paired drafted fights at round 9, such a build scored 21–22 points below the one-hander with a shield, and with the stronger two-handers below it still scores 16–18 below. Kept, the shield still works, because the fighter guards with a one-handed weapon in hand, a dagger included (`guardReady` in the AI). So the two-handers gained a third or more power and some accuracy and speed, judged with the shield kept. At round 9 in `sim items`, the macana is worth +11.6 points (champi +12.1), the two-handed macuahuitl +11.0 (quauhololli +13.8, macuahuitl +10.9) and the chángdāo +4.0 (dāo +4.8). Bots count a dagger as a hand for the shield now, and the shield's description says a dagger will do.

Spread 3.2, 2.3 and 2.4, against 3.1, 2.4 and 2.6 before; the round-9 range narrowed from 45.0–55.3% to 46.3–54.5%. The Inca gained most (+3.1 at round 6, +3.2 at round 9), then the Ming Soldier and the Hussite (+2.8 at round 6) and the Jaguar Warrior (+2.1 at round 9). The Egyptian lost 2.9 at round 9, the Mongol 2.5 and the Celt 2.4; the Legionary lost 2.4 at round 6 and the Zulu 3.6.

Tried and dropped:
- A two-hander's parry that grows with its stars and also works passively, as a shield's block does: 2–5 points for a two-hander without a shield, and it would have moved every warrior with a two-handed weapon.

The December 2026 missiles pass took on warriors who carry a long weapon and walked in to use it rather than shoot: the Landsknecht's arquebus was worth 0.5–4 points for 7g. Two AI flaws made shooting look cheap to give up:
- A loaded gun's shot counted as a third of its damage, because expected damage spreads a shot over the ticks it takes to reload. That's right for choosing where to fight, wrong for a shot ready now. Now a loaded missile counts its whole shot (`loadedShot`).
- A step counted in full even when the opponent was stepping the same way, which closes the range whether you move or not. Now it counts for what it adds (`meetHalfway`).

In `ai-lab duel` the new AI beats the old one 50.3%, 51.1% and 51.7% at rounds 3, 6 and 9 (12,000 games each, ±0.9); each change alone gained less. Missile weapons are worth more, firearms most. Values at rounds 3, 6 and 9 (`sim items`, before → after, rebalance included):
- Landsknecht arquebus +4.2/+0.5/+3.8 → +5.2/+2.7/+9.0; Māori musket +2.1/+0.9/+0.6 → +3.5/+3.6/+4.0; Rajput toradar +1.2/+3.4/+5.3 → +4.3/+9.4/+8.0; Zulu trade musket +6.1/+2.9/+6.9 → +9.0/+8.3/+8.7.
- Javelins hit hardest at polearm range, where the warrior's own spear is better, so they're thrown while the opponent closes. The AI change helped them less; the rebalance below did most: Spartan javelins +0.6/+1.3/+3.1 → +7.2/+6.1/+6.8, Celt gaesum +1.4/0.0/+3.2 → +7.4/+3.3/+6.1, Viking throwing spears +2.9/+3.6/+2.8 → +7.4/+6.8/+4.8.

The gun warriors rose (Hussite and Samurai +5.5 at round 9, Landsknecht +3.2), and the Viking, Spartan, Mongol and Celt lost 1.7–2.7; the spread went to 3.3, 3.0 and 3.2. The rebalance:
- Trimmed: tanegashima 46 → 44 power, accuracy 60% → 52%, misfire 8% → 10% (Samurai); píšťala back to 38 power, 50% accuracy and 15% misfire, now 4g; hákovnice accuracy 58% → 50%; Hussite crossbow 60% → 56%.
- Stronger: Spartan javelins 22 → 28 power, 55% → 62% accuracy, some penetration; gaesum (Celt) 24 → 26, 54% → 57%; Viking throwing spears 24 → 26, 55% → 58%, and the yew bow 55% → 58%; the Mongol war bow & heavy arrows 53% → 58%.
- Hussite mail shirt 3g → 2g.

Spread 3.2, 2.3 and 2.1, against 3.2, 2.3 and 2.4 before the pass; the round-9 range went from 46.3–54.5% to 45.4–53.7%. The new AI cost the macana some of the price pass's gain: at round 9 it's worth +7.0 to the champi's +12.9 (+11.6 to +12.1 before).

The second wave (December 2026) added four warriors, recruited like the rest: the Varangian, the Shaolin Monk, the Conquistador and the Moro. As first written they scored 46.1/48.1/50.7%, 55.5/44.5/38.7%, 56.8/52.9/49.0% and 56.5/50.3/48.4% at rounds 3, 6 and 9. `sim items` found why:
- **Stamina and footwork perks did nothing.** The Shaolin's Monk soldiers (+10 max stamina, better footwork) changed no fight's winner in 1,500 at any round, and the Moro's Sea raiders and the Conquistador's Long march were worth 0.0–1.7 points. Bots bought them anyway. They now give damage, accuracy or defense and are worth 3–6. The same held for the old warriors (see the footwork pass below).
- **Upgrades worth less than the starter:** the Shaolin's spear and monk's spade were 9–12 points below its 3g staff. Both are stronger, and an iron-shod staff is its tier-3 upgrade.
- **A two-hander in a shield pool:** the Moro's kampilan scored below no main weapon at round 9 (−1.5). It's one-handed now (the note says so) and worth +4.0 to the kris' +6.4.
- **The Varangian's axe** was tier 2, out of reach early. It's tier 1, and the Varangian starts with spear, sword and shield like the Viking.
- **Early strength trimmed:** the Conquistador's passive, sword-and-shield drill, crossbow and rodela; the Moro's starting spear and kalasag; the Shaolin's passive and staff.

They now score 50.5/50.7/50.4% (Varangian), 54.4/48.9/47.5% (Shaolin Monk), 55.3/51.2/50.4% (Conquistador) and 54.2/50.4/49.5% (Moro). With all 26 the spread is 3.1, 2.0 and 2.2 (3.2, 2.3 and 2.1 for the 22 before). New opponents moved some old warriors 2–3 points: the Persian, Mongol and Viking lost 2–3 at round 3, the Landsknecht 2.6 at round 9, and the Janissary gained 2.2 at round 9.

The third wave (December 2026) added eight warriors, recruited like the rest: the Ethiopian, the Joseon Soldier, the Agojie of Dahomey, the Akali, the Tlingit, the Hawaiian Koa, the Highlander and the Haudenosaunee. Two rules came with them: the shotel's hook round shields, and wooden armor. A research pass checked the notes and champions against museum and reference sources, and they hedge or drop what it couldn't confirm. As first written the new eight scored 31.0/29.2/24.5% (Agojie), 40.8/37.1/32.7% (Hawaiian Koa) and 45.2/42.8/36.8% (Tlingit) at rounds 3, 6 and 9, and the Highlander 57.4% at round 3. `sim items` found why:
- **No armor, no shield, few slots.** The Agojie fought in a tunic with four gear slots; by round 9 every one was ★★★ and every training bought, and its swords were worth nothing (it died before they mattered). It gained the tunic as armor (the note says it isn't), defense in its passive, its hand-to-hand training and its elephant hunters, and a stronger musket.
- **The main weapon pulled a wrestler out of the clinch.** With a leiomano at sword range the Hawaiian scored below the same build with no main weapon at all (−3.7 at round 6): it fought unarmored at sword range, not in the clinch where lua wins. The leiomano is now a clinch weapon (it's short), the two-handed palau gave way to a shark-tooth knife, and the pīkoi tangles a foe to bring it in.
- **Bots stuck with a ★★★ musket.** At 6g the Agojie's repeating rifle (worth +14 at round 9) never outbid a ★★★ trade musket, since bots then valued an item by price times stars; at 8g they take it. (Bots now value gear by what it does in a fight: see Rival bots.) The Tlingit's trade musket was worth less than its bow and bots bought it anyway, so the Tlingit has no gun (the note says why).
- **Duds:** the Akali's katar (−0.3 without a wrestling perk; now 2g) and mail shirt; the Joseon brigandine, no better than the quilted coat at 8 kg (now 7); the Highlander's pistol (+1 for 4g; now 3g and more accurate).

They now score 51.5/51.4/55.0% (Ethiopian), 52.1/50.1/52.0% (Joseon Soldier), 50.3/51.0/45.1% (Agojie), 47.9/48.4/51.4% (Akali), 48.2/48.5/48.8% (Tlingit), 49.7/54.0/48.1% (Hawaiian Koa), 54.1/50.2/50.8% (Highlander) and 53.2/50.9/47.6% (Haudenosaunee): the snapshot above. On seeds `w3a` and `w3b` the 26 before them have a spread of 3.0, 1.7 and 2.1, and all 34 have 2.7, 1.9 and 2.2. The new opponents cost the Janissary 4.3 points at round 3 (47.6% → 43.3%) and the Persian 4.5 (54.5% → 50.0%); nothing else moved more than 2.6. The Janissary's yatağan now cuts at 27 (from 25), which brings it to 45.1% at round 3 on those seeds, beside the Mamluk and the Knight (44.9%), and to 49.3/49.0/49.1% on the snapshot's (from 46.5/47.6/48.9%). Late in a run the lightly armored new warriors joined the old ones at the bottom: at round 15 the Hawaiian scored 39.5%, the Agojie 40.4% and the Tlingit and Haudenosaunee 41.6%, beside the Zulu's 41.2%, while the Legionary and the Knight scored 62–63%. The drill (under Run rules) brought them to 48.3%, 44.8%, 47.0%, 49.0% and 47.1%, and the Legionary and the Knight to 57.3% and 55.0%.

The footwork pass (December 2026) made footwork and weight training count. In paired fights (1,500 per round, one side given the bonus), +0.07 footwork changed no winners and +10 max stamina was worth 0.5–0.9 points, against about 2.5 for +3% defense. Footwork only decided contested steps (about one fight in a hundred) and clinch escapes, and weight training only cut stamina costs. Now:
- **Footwork is dodge:** each point of `mobility` from passives, perks and sets adds 0.4 to dodge, so "better footwork" (0.05) is +2% dodge, worth about as much as +2% defense.
- **Weight training is dodge too:** "carried weight costs 15% less stamina" now also makes armor weight wear down 15% less dodge. The Knight's and the Legionary's passives had done almost nothing; 15% is worth about 1.8 points.
- **Fatigue is unchanged.** Starting it at 85 stamina instead of 25 would have made +10 max stamina worth about 2 points, but it moved many warriors 2–5 points and widened the spread, so it was left out. Passives that were only stamina got a second stat: the Spartan's Agoge +3% defense, the Landsknecht's Mercenary +3% damage. The Legionary's Veteran of the legion gained +2% defense, the battle standard 2% more defense, and the night raid order costs the foe 2% accuracy too (worth about +4 points to whoever issues it, from about +2).
- **Re-sized so each warrior lands near where it was:** where a bonus had paired dead footwork with real defense, the footwork replaced the defense (Zulu, Shaolin Monk, Apache, Medjay scout, Chaski runner, Apache war leader). Skirmisher went from 0.1 to 0.05 footwork, Feigned retreat from 0.1 to 0.05, Gaesatae from 0.08 to 0.05, the Comanche's passive to 0.025 without its ranged accuracy, and the Taiaha and patu and Desert raider sets lost their footwork. Raised in armor went from −40% to −25% weight, Forced march from −25% to −15%, the white harness from −20% to −10%, and Othismos from +6% to +4% damage.

Before re-sizing, real footwork took the spread from 3.1/2.0/2.2 to 5.1/3.8/3.7: the Apache, Zulu, Māori, Comanche, Inca, Shaolin Monk and Egyptian gained 3–9 points. After it the spread is 3.1, 1.6 and 2.0, and the round-9 range 46.6–54.5% (44.3–54.2% before). The Māori went from 44.3% to 48.3% at round 9, and the Egyptian from 44.9% to 48.9% at round 6. Fights got about 0.3 ticks longer.

The clinch pass (December 2026) made the clinch count. Drafted fights reached it 6–9% of the time and spent 3–5% of their ticks there. About 80% of builds carry a dagger, yet daggers did 2–4% of all damage, and +12% clinch accuracy, all that the seven wrestling perks gave, was worth nothing measurable in paired fights (3,000 per round). Now (see The clinch, under How a fight works):
- **Gaps:** thrusts in the clinch find gaps in armor 20% more often.
- **Throws:** a blow landed in the clinch throws the opponent 15% of the time, and they lose their next action. The wrestling perks add to it (`takedown`): Glíma, Yoroi kumiuchi, Seizing captives and the Shaolin Monk's Wrestling 40%, Palē and Armored wrestling 30%, Kushti 20%. The Clinch fighter set adds 15%.
- **Short blades for pools without a dagger:** the Persian's akinakes works at 60% in the clinch (from 40%), and so does the Zulu's iklwa (from 50%).

Fights now reach the clinch 13%, 22% and 21% of the time at rounds 3, 6 and 9, spend 7–14% of their ticks there, and 16% of them end with a blow there at rounds 6 and 9 (3–6% before). In `sim items` the wrestling perks went from −0.5 to +4.7 points, mostly about 1, to −2 to +8, mostly 3–7; the Samurai's Yoroi kumiuchi stays weak late, since late Samurai builds seldom clinch. A dagger is worth about 3 points to a drafted build that carries one (1–3 before), and much more to clinch fighters: 11–15 to the Knight, 4–11 to the Spartan. Main weapons lost about a point, from 5–7 to 4–6, as fights moved from sword range into the clinch. Fights are 0.1–0.3 ticks shorter.

Before the retune the Rajput gained 8 points at round 3 (Kushti is a cheap first perk) and the Spartan 3 late. The Persian, the Inca and the Zulu, whose pools have no dagger, lost about 3 at round 6, and still lose 2–3 there after it (Persian 51.4% → 48.4%, Inca 51.0% → 48.5%, Zulu 53.5% → 51.5%), less by round 9. The spread is 3.1, 1.5 and 2.0, as before, and the round-9 range 46.9–54.0%. The Rajput, among the weakest early, went from 47.4% to 51.7% at round 3.

The round-3 pass (December 2026) narrowed round 3, where the Mamluk scored 42.3% and the Shaolin Monk and the Inca 55.8% and 55.3%. Two starting kits and one item changed:
- **The Mamluk starts with its turs** (round shield). Round-3 builds held one 87% of the time anyway, but buying it took 3 gold that the first rounds needed for armor. Mamluk 42.3/46.6/51.1% → 45.2/50.3/52.8% at rounds 3, 6 and 9.
- **The Inca starts with the cane helmet in place of the quilted cotton tunic**, and must buy the tunic. Inca 55.3/48.5/50.6% → 52.2/48.8/49.7%.
- **The Shaolin Monk's staff** (tier 1) hits for 21 blunt, from 22. Round-3 builds carried it 94% of the time, round-6 builds 68%, round-9 builds 8%. Shaolin Monk 55.8/50.3/50.2% → 52.9/49.2/50.0%.

The round-3 spread went from 3.1 to 2.5 and its range from 42.3–55.8% to 45.2–54.2%. Rounds 6 and 9 barely moved (1.4 and 2.0). Champions did not move either: drafted builds score 41.3%, 41.9% and 34.2% against the round-4, round-8 and final ones. Tried and dropped:
- A stronger thrust for the Mamluk's sword (14 → 18) added about a point.
- An Inca with no armor in the kit lost 4.7 points at round 3, but also about a point at round 6, which put it at the bottom there.
- A staff at 20 cost the Shaolin Monk 2.3 points at round 6.

When the AI learned to use shields and armor properly (with six warriors then), the Legionary went to 74% and the Samurai fell to 26% by round 9. The rebalance that followed:

- two-handed blows bypass 60% of shield block, and two-handed guards parry
- synergies no longer add shield block
- smaller nerfs to Shield work, the drill, the manica, lorica segmentata and the veteran perk
- new defense on the Samurai and Jaguar Warrior passives
- the Legionary passive changed from accuracy to carrying weight
- better naginata and nodachi

**Thin pools.** Before market tiers and relics, bots had maxed every item their pool offered by round 9. Their build was then worth 51g for the Zulu and 62–71g for the Comanche, Māori, Apache and Inca, against 78–89g for full pools, and they trailed at round 9: Zulu 43%, Māori 45%, Comanche 45%, Inca 46%, against 59.5% for the Legionary (two seeds × 20,000 drafted fights). These cultures didn't wear limb armor, so the fix is gold sinks open to every warrior, not invented armor.

In December 2026 three pools gained limb armor with a historical basis:
- Viking: splinted arm and leg guards after the Valsgärde 8 grave.
- Spartan: an archaic bronze arm guard.
- Jaguar Warrior: matemecatl arm bands and cotzehuatl greaves.

At round 9 the Viking went from 45.5% to 52.5% and the Spartan from 48.7% to 53.2%. The Aztec pieces made no difference: the Jaguar Warrior fills every slot already, and its late-game trouble lies elsewhere.

Events between rounds stretch this a little, because they make gold go further. Over two seeds of 20,000 drafted fights, the spread of warrior scores at round 9 is 4.0 points (standard deviation) with events and 3.4 without. Most of that comes from the veteran's half-price techniques. No warrior moves by more than 3 points; the Legionary, already on top, goes from 56.5% to 58.8%.

Market tiers and relics were the gold sinks. The snapshot of the day had the Zulu at 48.2% and the Māori at 45.4% at round 9, against 53.7% for the Legionary, with the Comanche at 51.1%, the Apache at 51.6% and the Inca at 51.6%.

The drill (under Run rules) and bots that look ahead (see Rival bots) did the rest: at round 15 the Zulu score 50.1%, the Māori 54.6%, the Comanche 50.5%, the Apache 49.0% and the Inca 46.9%.

### Iconic kits are lopsided by design

Iconic kit value (items and training) ranges from the Knight's 36g down to the Māori Toa's 10g (Legionary and Mamluk 31g, Ming Soldier 30g, Rajput 29g; Gladiator and Agojie 14g, Shaolin Monk 12g). With those kits the Knight beats 19 of the other 21 warriors 60–90% (1,000 fights each way). Plate plus a poleaxe is simply better equipment than a bronze-age or obsidian kit. The exceptions have answers to plate: the Janissary's tüfek, a matchlock musket, scores nearly all its kills and beats the Knight 65%, and the Inca is even (47% for the Knight) with sling stones and a star-headed mace. That's a defensible historical answer, which is why Settle the debate offers kits and drafts and shows the kit value instead of nerfing plate.

## Known gaps

- **Balance numbers reflect bot drafting.** Three bots in four run an economy (see Rival bots), but they're heuristics, and the rest buy at random. Real players will find stronger builds. Treat the report as a smoke test, not a verdict.
- **The bots' gear model misses 7% of clear choices.** Measured against paired fights in drafted builds (every slot, each item at ★ and ★★★, rounds 9 and 12, 300 builds per warrior), it picks the winner in 588 of the 631 pairs that differ by 5 points or more (December 2026, with tier-2 effects; 576 of 619 before them, 501 of 562 before the signature pass). Most misses are main weapons (33 of 43): it overrates heavy cutting blades, such as the Ethiopian's gorade over the shotel (by up to 14 points), the Ming changdao and the Highlander's claymore, and underrates the Zulu's isizenze. Other range weights or speed values, a field of ★★ or ★★★ builds, or a shield that doesn't count behind a two-hander all did as well or worse (92.4–93.2%). The trade musket and the jubba it once misjudged are now within 5 points of what it prefers.
- **Four tier-2 items lose to a tier-1 rival even at ★★★**, by 3.5–7 points, so their effects don't close the gap: the gorade to the shotel, which gets past half a shield; the liwi bolas to the waraka's 14 stones; the macana, two-handed, to the champi and the Inca's shield; the trade hatchet to the ball-headed club. They're side-grades for now.
- **Four pools have no dagger** (Inca, Māori, Persian, Zulu): their sources give them none. They fight in the clinch with short main weapons; the akinakes and the iklwa grapple at 60% to make up for it. Since the Persian's passive and the Celt's mail were fixed, the Persian scores 46–49% from round 6 on, and the Māori, with no dagger either, 52–55%: the dagger isn't the whole story.
- **Horses moved a few warriors in the bot drafts** (8,000 fights a round, two seeds): the Knight up about 3 points from round 6, the Comanche down 5–7 at round 9. The Comanche's drop is mostly to riders (its round-9 builds often lack a polearm to brace) and partly bot shopping: offered a fourth training, bots buy training more often and gear less. Worth watching with real players before tuning.
- **Stamina is a minor stat.** Fights of 7–8 ticks push anyone into exhaustion in only 11–12% of drafted fights, so +10 max stamina is worth under 1 point and stays a rider on other bonuses. Fatigue that bites earlier would change that, at the cost of a full rebalance; the footwork pass chose footwork dodges instead (see Snapshot).
- **Fights are short:** 6.7 to 7.6 ticks on average by round, down from 14 before the AI rework, because fighters attack instead of dancing.
- **The AI is one tick deep.** It doesn't plan combinations, such as baiting a guard and then recovering. It reads habits, not tempo. A headroom probe found two-tick plans worth 0.6–0.9 points of win chance per decision at rounds 6 and 9 (±0.5) and none at round 3, spread over one-off moments, so two-ply search isn't planned (`docs/BACKLOG.md`, Two-ply fight AI).
- **Historical liberties**, flagged in each item's `note`:
  - knight crossbow (not knightly)
  - heater shield alongside plate (anachronistic)
  - second wave: the Shaolin Monk's crossbow and monk’s spade, the Varangian's bow and limb armor, the Conquistador's morion (a few decades late) and a one-handed kampilan
  - every warrior spans several centuries of gear
  - the two-handed-vs-shield rule is a simplification
  - Aztec gear is the least certain, since the sources are mostly post-conquest Spanish accounts and codices. Worth a review by someone who knows the material.
- **The plain-JS prototype lags the Godot client:** no music, sound effects, ambience, armory, daily challenge, unlocks, tips, achievements or online play (see `docs/BACKLOG.md`, Web version parity). It's kept as the reference engine and its tools; to play in a browser, use the Godot client's web export ([Web build](#web-build)).
- **Battlefield ambience is weather and wildlife only.** The licensed packs have no crowd or distant battle to use.
- No PWA shell yet. Online play has no accounts or passwords: a player is a secret token on the device. A link code moves it to another device, and a lost token is a new player (`docs/MULTIPLAYER.md`).
- **The Android build is debug-signed**, not ready for a store (`docs/BACKLOG.md`, Store readiness).
