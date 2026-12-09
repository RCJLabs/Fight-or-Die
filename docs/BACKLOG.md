# Backlog

Ideas from the December 2026 brainstorm, roughly in the order we plan to
take them. Effort: S = under a day, M = a couple of days, L = a week or more.
Rule and data changes still go JS first, then `npm run export:godot`, then
the Godot port (see CLAUDE.md).

## Next up (6 December 2026)

What's left open after the second brainstorm, in the order we'd take it.
Details live in the entries below.

1. **Store readiness** (M): release-signed Android AAB, adaptive icons, Play
   Store listing with screenshots and a privacy policy (the online features
   send builds and a device id), and a Windows installer. See Far future.
2. **Host the web build** (S): itch.io or GitHub Pages; the export already
   works. Gives a link to share alongside the store page.
3. **Ranked ladder and durable accounts** (M): on the Fly.io server, so a
   player who loses every linked device keeps their name and rating. See
   Far future, Multiplayer, and `docs/MULTIPLAYER.md`.
4. **Warriors the scenarios are waiting for** (M): a British line
   infantryman (unlocks Isandlwana) and an Anglo-Saxon huscarl (replaces the
   borrowed Varangian at Hastings). JS data first, then export.
5. **Android TV** (S–M): banner and leanback listing, and the remote's
   D-pad, which sends keys, not a controller's buttons.

## Recommended first

- [x] **Arenas and conditions** (M): open field, rain, mud, forest, night
  and desert heat, drawn from the run seed from round 2 and shown in the
  shop. At round 6 they move warriors by up to about 9 points.
  - [x] ~~Follow-up: rival bots shop for the battlefield.~~ Tried and
    dropped (December 2026): valuing items by how the coming arena spoils
    them changed 0–4% of bot builds and moved win rates by ≤0.1 points.
    Bots buy most of what they can afford, and one round of shopping can't
    reshape a build.
- [x] **Armory / codex screen** (S): every item by culture, with stats,
  historical note, kit and synergy membership, drawn on its warrior (Godot).
- [x] **Music that rises with the fight** (S): the fight tracks' calmer
  versions play in sync and crossfade up as the fighters close in and bleed.
  Rebuild the audio folder (tools/import_audio.gd) to get the new layers.
- [x] **Daily challenge** (S–M): one draft seed per local date, one try a
  day, a streak, and a copyable result (Godot).
  - [x] Follow-up: a leaderboard. Done with the online server (December
    2026): the server replays each finished daily and ranks it
    (`docs/MULTIPLAYER.md`).
- [x] **Fighter portraits** (S–M): tokens 28 px and up show the warrior in
  their historical kit, drawn once by the fight-stage renderer (Godot).

## Gameplay depth

- [x] **Market tiers, freeze and streak gold** (M), after Battlegrounds and
  TFT: the market's tier is bought, and its price drops each round you wait.
  Buying a tier restocks the market. Freeze keeps the shop's offers, and
  win or loss streaks pay +1/+2g. The round-9 spread narrows (sd 4.1 →
  2.8): every warrior pays the same for tiers, which costs full pools real
  gear and thin pools only gold they couldn't spend.

- [x] **Relics and masterworks** (M), after TFT's artifacts and
  Battlegrounds' trinkets and triples: nine rare items open to every
  warrior, six for the fight and three for the run (interest, plunder,
  rerolls), in two relic slots. From market tier 4 every shop offers one,
  and a ★★★ masterwork of tier-2+ gear discovers one free. The round-9
  spread stays at 2.7; the Zulu, Māori and Comanche gain 2–3 points.
  - [x] Follow-up: the Hussite lost 3.6 points at round 9. It's back to
    48.9% now that rival bots win champion relics too.
- [x] **Events between rounds** (M): a travelling smith, an old veteran, a
  merchant caravan, spoils after a win, a lingering wound after a loss
  (`src/data/events.js`). Rival bots take the smith, veteran and caravan
  offers. They widen the round-9 spread a little (sd 3.4 → 4.0), which more
  items for the thin pools should address.
- [x] **Conditional tactics** (M): Plan B, one tactics switch per build:
  when badly hurt, well ahead, their missiles are spent or exhausted,
  change range, target and/or tempo for the rest of the fight. A small
  lever (under 1 point on average, up to about 2 per warrior), as tactics
  are; rival bots don't use it.
- [x] **Champions** (M): famous fighters at loot rounds 4 and 8 (win: a
  relic; lose: nothing) and a final champion after 10 wins, who decides
  the crown. Drafted builds score 42%, 45% and 33–35% against them.
  Rival bots win loot relics 40% of the time; the round-9 spread is
  unchanged (2.7 → 2.8).
  - [x] Follow-up: the final ranged from 28% to 44% by champion (measured
    again after the turtling fix, 2 × 60,000 fights). Each final champion now
    carries their own number of relics (1–6, `finalRelics`): 33–38%, 35%
    overall as before; loot champions unchanged.
- [x] **Synergy breakpoints** (S), after TFT's trait tiers: seven
  signature sets pay part of their bonus before they're complete (two of
  three jaguar regalia: +3% damage). No warrior moves more than 0.7
  points; the spread is unchanged. The shop shows each breakpoint.
- [x] **Battle orders** (M), after Battlegrounds' tavern spells: one
  order per fight, for gold, refunded if changed: ambush, night raid,
  battle fury, stakes, scouts, choose the ground (`src/data/orders.js`).
  Each is worth 2–3 points in a typical fight, and 4–12 where it fits the
  matchup. Rival bots issue them when they have gold left. The spread is
  unchanged. `npm run sim -- orders` measures each one.
  - [x] ~~Follow-up: rival bots could save gold for orders and pick them
    for the matchup.~~ Done with smart bots, below.
- [x] **Smart rival bots** (M), after a TFT player's economy
  (`src/data/bots.js`): spend freely through round 3, bank the interest
  cap, break it only for a strong buy, spend it down from round 9. They
  buy the most value per gold and order for the matchup, in the fight
  that's played. Against the old greedy bot: 50% at round 3, 46–48% at
  round 7 while banking, 54–56% at round 9 (`npm run sim -- bots`).
  - [x] ~~Follow-up: the Legionary scores 60.2% at round 9 with smart
    bots (57.3% before).~~ Banked gold buys more for deep pools. The
    Legionary kit now gives +2% accuracy, not +3%: 58.0% at round 9, and
    the spread is 2.8 (3.1 before the cut). A lorica segmentata at 8g
    instead of 7g changed nothing.
  - [x] ~~Follow-up: bots read your warrior by its iconic kit.~~ They
    read the build you last fought with (a run's history records whether
    it had a ranged weapon). No warrior moves more than 0.9 points: the
    Knight, Māori and Legionary shifts come from the bank, not the orders.
- [x] **Top bar fits the window** (S): on a 1280-wide desktop, long names
  (Persian Immortal) pushed every screen off its right edge, and on phones
  the bar was 14 px too wide for every warrior. It now gives up the name,
  then spacing, then the title, then dividers, down to 16:9 phones.
- [x] **Fix the leg-targeting trap** (S): leg wounds now cost dodge
  (−6%/level, even in heavy armor) and power (−10%/level). Every target
  choice is now within 48–52% (legs had been 45%).
- [x] **Turn timers, and runs that go on without you** (S–M): deadlines
  for the draft pick, the run start, the shop and the fight result, shown
  in the top bar and on the main button. A run left alone, or closed, keeps
  being fought on schedule; coming back lists what you missed (Godot).
- [x] **Item balance pass** (S–M): `sim items` measures each item by
  replaying the same drafted fights with one slot swapped. Nine data
  changes for weak warriors' duds and the strong warriors' best armor:
  flintlocks reload in a tick, the hákovnice aims steadier, Chaski runner,
  Gaesatae, a one-handed Apache lance, less coverage on the lorica
  segmentata and plate cuirass. Round-9 spread 3.0 → 2.5 points.
- [x] **Swords and the clinch** (M): two fight rules. A long weapon that
  misses at polearm range lets its target slip inside to sword range (50%),
  and a landed blow stops a rush into the clinch (30%). A build's main
  weapon went from +2.7/+1.8/+1.8 over none to +6.5/+4.4/+3.3 at rounds
  3/6/9. Eleven items retuned after. Then the AI learned to look a step
  ahead (opponents see a clinch coming), which lifted the Rajput's swords
  above nothing: main +7.8/+6.6/+6.0, below nothing for 1/3/2 warriors.
  Seven more items retuned; spread 3.1/2.4/2.6.
- [x] **Missiles for spear carriers** (S): the AI counts a loaded shot in
  full (`loadedShot`) and doesn't step when the opponent is closing anyway
  (`meetHalfway`): duel 50.3/51.1/51.7%. Arquebus +4/+1/+4 → +5/+3/+9;
  javelins buffed for the Spartan, Celt and Viking (+5–7 now), guns trimmed
  for the Samurai and Hussite. Spread 3.2/2.3/2.1.
- [x] **Bots replace by value** (S): done with a price pass. A held item
  counts as its price plus a quarter per star (`starValue`), a swap costs its
  price less the refund, and no swap strands a shield or costs a synergy
  breakpoint. `sim items` on every warrior found 28 dear items worth less
  than cheap ones; 19 weapons buffed, 11 more items cheaper. Spread
  3.2/2.3/2.4. 34% of Māori now swap to the tewhatewha (16% before); most
  still triple the taiaha, which moved their score 0.3.
- [x] **Two-handers in shield pools** (M): the macana, chángdāo and
  two-handed macuahuitl gained a third or more power, judged with the shield
  kept (the AI guards behind it with a dagger in hand); now level with the
  one-handers in `sim items`. Dropping the shield still costs 16–18 points.
  Bots count a dagger as a shield hand. A parry rule was tried: 2–5 points.
- [ ] **Two-ply fight AI** (L): baits and feints. Not recommended for now.
  A headroom probe (December 2026: 600 decisions per round, forced plans
  played out 60 times, picked on one set of rollouts and scored on another)
  found the AI within 0.3–0.7 points of win chance of the best one-tick move,
  and two-tick plans worth 0.6–0.9 more at rounds 6 and 9 (±0.5), none at
  round 3. The gain is spread over one-off moments: forced "guard, then
  strike" lost 3.1 ±0.3 points to the AI's own choice over 7,000 states, in
  every situation, and `riposteFollow` peaks at its current 1 (0.5–2 swept in
  `ai-lab duel`). Expect 1–3 duel points for the effort, and much slower sims.

## Progression

- [x] **Unlocks** (M): start with the 12 first-wave warriors; beat one
  of the others twice (as a rival or a champion's warrior) to recruit it.
  Drafts always offer six you can pick; the daily offers everyone (Godot).
  The web version keeps every warrior open.
- [x] **Achievements** (S–M): 20 goals across runs in four groups (fights,
  runs, builds, roster), set from bot careers (`sim achievements`); a list
  screen, toasts, and the run's on the end screen (Godot).

## Presentation and feel

- [x] **Fight juice** (S): slow motion and shake were already in; added
  hit-stop on heavy blows and phone vibration (follows the sound setting).
- [x] **Battlefield ambience** (S): a quiet bed under each fight, by
  setting: wind (dawn, noon, dusk, mud), arctic wind (snow), rain with
  thunder, desert wind (heat), crickets (night), insects (forest). It
  follows the sound setting and loops by crossfading. The owned packs have
  no crowd or distant battle; those wait for a pack that does (Godot).
- [x] **First-run tutorial** (M): one-time tips that point at each
  screen's controls, plus ones that wait for events, champions, relics and
  recruits. The clock stops while a tip is open; Skip, and a title-screen
  button to see them again (Godot).
- [x] **Fight speed and skip on phones** (S): on a phone the header drops
  the names (the stage shows them) for three thumb-sized buttons: pause,
  one speed button that cycles 1×, 2×, 4×, and skip. Tapping the stage
  pauses or plays it everywhere, with a marker; toasts no longer cover the
  controls (Godot).
- [x] **Art pass on the fighters** (M): heads in profile with nose, jaw,
  eye, brow, mouth and ear; hair and helmets the right way round; beards
  and moustaches on the jaw; a neck; light and shade on the torso. The
  title and draft cards show the warrior full-length in their kit.
- [x] **Shop and fight UI pass** (December 2026, Godot):
  - The fight camera keeps both fighters in view, fallen or knocked back:
    it may zoom out to 0.7 and pulls back faster than it closes in.
  - Item pictures on every market card, loadout slot and scout row
    (ItemIcon, drawn by the fight-stage renderer), framed bronze, silver
    or gold by tier (violet for relics), with star pips and a badge for
    the signature effect.
  - Buy feedback: the picture flies to its slot, a ★★★ gets a gold ring
    and a chime, and the gold counts down.
  - Paper-doll loadout: your warrior in their gear, held slots on the
    left, worn on the right, training and relics below.
  - A versus card before each fight (tap or Space to start).
  - Toasts sit in the top bar, clear of the page.
  - Fight callouts carry the effect's badge, stack without overlapping
    and keep clear of the blood bars.

Still open from the same UI brainstorm:

- [x] **"What it changes" on offers** (S–M): each weapon, armor or
  shield offer shows ▲/▼ Offense and Defense against what you hold (damage
  dealt and kept off per tick against every iconic kit: `GearValue.strength`,
  what bots shop by), or "No gain"; the details add the weight change.
  Synergy pills ("+ Bow and saber") were already there.
- [x] **Fill the empty item panel** (S): on desktop, until something is
  selected the panel shows the next opponent: who, their figure and
  passive, their gear as small pictures (click for details), synergies
  and tactics, and a link to the Scout tab; on phones, a shorter version
  in the details card. Escape in the shop lets go of the selection first,
  back to the opponent.
- [x] **Draft reveal** (S): rival picks were already revealed one at a
  time. A rival picking now shows a face-down card that turns over on
  their warrior, and the warrior's tile in the grid flashes as it's taken.
- [x] **Title screen banner** (S–M): the selected warrior stands large on
  a backdrop near their home (snow for the Viking, heat for the Zulu),
  breathing and now and then raising their weapon, taking guard, shifting
  their weight or drawing another weapon (`FightStage.start_idle`), with
  who they are beside them. The roster is a compact grid below that fits
  the width and scrolls if the window is short. Warriors not recruited are
  dark silhouettes (`FightStage.silhouette_material`) in the grid, the
  banner and the phone card.
- [x] **More battlefields** (M): the open field rotates through eight
  landscapes by round: dawn, a river ford, noon, the steppe, dusk, a
  coast, snow and a highland pass (`FightStage.OPEN_SCENES`). Each
  warrior has a home landscape (`HOME_SCENES`): a champion on an open
  field meets you there, and the title banner shows them there. Art
  only. The new landscapes take wind for ambience; the packs have no
  river or sea (rerun tools/import_audio.gd for the manifest).
- [x] **Look-and-feel pass** (M): headings and the top bar's name in
  Alegreya SC Bold (SIL OFL, `godot/ui/fonts/`), chosen from five free
  fonts; body text unchanged. The page is parchment (grain, fibers, faint
  blotches, warmer edges; leather grain in dark mode), a shader on the
  background (`UiTheme.paper_material`) that cards let through faintly.
  Empty slots show a faint picture of what goes there. Clear of the
  *Deadliest Warrior* look (CLAUDE.md).
- [x] **Dialog titles** (S): a dialog's title sits in its own bar, inside
  the dialog's frame (UiTheme `DIALOG_TITLE_H`); it was drawn on whatever
  lay behind, the top bar on a phone. Done 8 December 2026.

## Content

- [x] **More armor for thin pools** (S–M): limb armor with a historical
  basis for the Viking (Valsgärde splints), Spartan (bronze arm guard) and
  Jaguar Warrior (matemecatl, cotzehuatl). Viking +7 and Spartan +4.5 at
  round 9.
  - [x] Follow-up: the Zulu, Māori, Comanche, Apache and Inca wore no limb
    armor and max out their pools by round 9 (build value 51–71g against
    78–89g). They needed gold sinks open to every warrior: market tiers and
    relics now give them that.
- [x] **Second wave of warriors** (L): the Varangian, Shaolin Monk,
  Conquistador and Moro, recruited like the rest of the first wave. Each
  scores 47.5–55.3% at rounds 3, 6 and 9; the spread with all 26 is 3.1,
  2.0 and 2.2 (README, Snapshot).
  - [x] Follow-up: champions for them and for the five first-wave warriors
    without one: Cuauhtémoc, Hasan of Ulubat, Hydarnes, Te Rauparaha, Manco
    Inca, Ragnvald, Tanzong, Bernal Díaz and Sultan Kudarat (December 2026).
    Every warrior has one now. The new finals score 32–45%, inside the old
    range; Manco Inca is the hardest loot champion at round 4 (30%).
- [x] **Footwork and stamina do almost nothing** (M): taking "better
  footwork" out of the Māori's or Comanche's passive, or +10 max stamina out
  of the Apache's, changes at most 4 winners in 1,500 drafted fights (0.1
  points, December 2026). Footwork only decides contested steps and clinch
  escapes; 7–8 tick fights seldom exhaust anyone. Done (December 2026):
  footwork adds dodge (`FOOTWORK_DODGE`), weight training cuts the dodge that
  armor weight costs, stamina-only passives and perks gained a real stat, and
  every footwork source was re-sized. Spread 3.1/1.6/2.0. Fatigue that starts
  earlier was tried and left out (README, footwork pass).
- [x] **The clinch is a sideshow** (M): drafted fights reached it 6–9% of
  the time, daggers did 2–4% of the damage though 80% of builds carry one,
  and the seven wrestling perks were worth about nothing. Done (December
  2026): thrusts in the clinch find armor gaps more often, and a blow landed
  there can throw the opponent (`CLINCH`), more often for wrestlers
  (`takedown`). Fights reach the clinch 13–22% of the time; wrestling perks
  are worth 3–7 points; spread 3.1/1.5/2.0 (README, clinch pass).
- [x] **Round-3 outliers** (S): the Mamluk scored 42.3% at round 3, the
  Shaolin Monk 55.8% and the Inca 55.3%. Done (December 2026): the Mamluk
  starts with its turs, the Inca with the cane helmet in place of the quilted
  tunic, and the Shaolin Monk's staff hits for 21, from 22. Round-3 spread
  3.1 → 2.5, range 45.2–54.2%; rounds 6 and 9 barely moved (README,
  round-3 pass).
- [x] **Third wave of warriors** (L): the Ethiopian, Joseon Soldier, Agojie,
  Akali, Tlingit, Hawaiian Koa, Highlander and Haudenosaunee, recruited like
  the rest, each with a champion (Ras Alula, Gwak Jae-u, Nawi, Akali Phula
  Singh, K’alyáan, Kekūhaupiʻo, Alasdair Mac Colla, Joseph Brant). New
  rules: the shotel hooks round shields (`hooksShield`), wooden armor
  (`wood`), and signature sets can count a training (`parts.perks`). Each
  scores 45.1–55.0% at rounds 3, 6 and 9; the spread with all 34 is 2.7,
  1.9 and 2.2, against 3.0, 1.7 and 2.1 for the 26 on the same seeds
  (README, third wave). Full muster now takes bots a median of 40 runs.
  - [x] Follow-up (S): the Janissary lost 4.3 points at round 3 to the new
    opponents (43.3%), the lowest there with the Mamluk (43.2%). The
    yatağan cuts at 27 (from 25): 45.1% on those seeds, beside the Mamluk
    and the Knight (44.9%), and 49.3/49.0/49.1% at rounds 3, 6 and 9 on the
    snapshot's. The Mamluk is still the lowest at round 3 (43.4%); it
    recovers to 51.4% by round 9.
- [x] **Late rounds favor armor** (M): at round 15 the Legionary and the
  Knight scored 62–63% and the lightly armored 38–42% (Zulu, Persian,
  Shaolin Monk, Hawaiian Koa, Agojie, Tlingit, Haudenosaunee), against a
  2–3 point spread at rounds 3–9. The cause was pool depth, not armor as
  such: thin pools held every item ★★★ and every training by about round
  10 and banked gold they couldn't spend. More stars, relic slots, armor
  penetration and no limb armor all left the round-15 spread at 5.4–6.2.
  Now a **drill** in the shop (5g a level, up to 8, +2% damage and +1.5%
  defense each) takes that gold; bots drill only once nothing is left to
  buy. Spread 4.8 → 3.4 at round 12 and 6.6 → 3.3 at round 15, range
  43.8–57.3%; rounds 3–9 unchanged. Final champions carry four relics
  (from six), so the final stays at 34%; by champion it ranges 23–46%
  (from 22–53%) (README, Run rules).
- [x] **Bots value gear by what it does** (M): price said a ★★★ cheap
  item was worth keeping over a dearer one, and stars a flat bonus. Now a
  build's fight strength is damage dealt over damage taken per tick
  against every iconic build, weighted by range (`src/engine/gear-value.js`);
  a swap or upgrade is worth what it adds. Fitted to paired fights: ★ and
  ★★★ items of every pool and slot at rounds 8 and 12, 501 of 562 clear
  pairs ranked right once a missile shot counts in full (reload aside) and
  speed counts 5% a point. Against price-minded bots on a fixed field,
  +3.3/+2.4/+1.1/0 points at rounds 6/9/12/15. Godot reads the per-item
  values from `godot/data/gear-values.json`. Spread 2.8/2.0/3.0 at rounds
  3/6/9 (from 2.8/1.9/2.3) and 3.4/3.9 at rounds 12/15 (from 3.4/3.3): gun
  pools gained, the Zulu fell to 42.9% at round 9 and 40.3% at round 15
  (README, Rival bots and Known gaps).
- [x] **Tier-3 signature effects** (M): every tier-3 weapon, armor and
  shield has one effect of its own (`SIGNATURES`: knockdown, hold off,
  bleed, sunder, parry, first blow, proof, fitted, rank, steady, shield
  hook); the bronze cuirass, sica and slat armor moved up to tier 3. Tuned
  in paired fights on drafted round-9 and 12 builds: each effect adds
  1.2–4.0 points, and a ★ tier-3 item is within 2.5 points of the best ★★★
  lower-tier one (bar the plate armors, +7.9, and the white shield, +4.4).
  Hold off became defense in hand, Sunder cuts stopping power from the blow
  that splits it, Proof stops only missiles, and the AI counts a bleeding
  cut as one turn of bleeding (four made it chase them). Spread 2.8/2.2/2.7
  at rounds 3/6/9 and 3.5/3.7 at rounds 12/15 (from 2.8/2.0/3.0 and
  3.4/3.9); Haudenosaunee, Tlingit, Māori and Hawaiian +2.5–4 at round 15,
  Moro, Ming and Hussite −2.6–3.9 (README, Signature effects and Snapshot).
- [x] **Bots see every signature effect** (S): the six that damage and
  dodge don't count multiply a build's strength by their measured worth
  (`signatureValue`, 36 win-rate points per unit of log strength). Against
  a fixed field, +1.1/+1.0/+0.4/+1.0 at rounds 6/9/12/15 for the warriors
  with such items; Zulu +3–6 (white shield), Shaolin +6–7, Māori +3.
- [x] **Zulu late game** (S): bots with nothing left to buy look ahead to
  an item's ★★★ worth less the drill its gold would buy (`pathShare`), so
  a ★★★ iklwa makes way for an isizenze. Zulu 44.5/43.1/39.6% →
  45.6/45.5/49.9% at rounds 9/12/15; spread 3.7 → 3.2 at round 15. The
  model still undervalues the trade musket (2–3 points in paired fights).
- [x] **Known gaps pass** (M): the Knight starts with a spear, the
  Legionary with a pilum; plate and segmentata 8g. Knight 43.9 -> 47.7%
  at round 3 and 58.0 -> 57.5% at 12, Legionary 46.0 -> 51.5% and
  57.6 -> 55.3%; spread 2.5/2.4/2.6/3.2/3.3 at rounds 3-15. Bots still
  buying look ahead too (pathEarly 1.5; Maori tewhatewha 41 -> 58%). Main
  weapons re-measured level with missiles and body armor; the gear model
  re-measured at 93% of clear pairs (misses mostly main weapons).
- [x] **Persian Immortal and Celt late** (S): the Persian's passive was
  mostly stamina (worth under a point), now +4% defense; the Celt's mail
  was the worst in the game (80% for 5g), now 85% for 4g, and its passive
  adds +2% defense. Persian 45.8/45.5/45.2/44.8% -> 48.5/47.2/47.5/46.0%
  at rounds 6-15, Celt 42.5/43.5% -> 44.6/46.8% at 12-15; spread
  2.4/2.3/2.5/3.0/3.1.
- [x] **Tier-2 effects** (M): a ★ tier-2 item was 2.7 points behind the
  best ★★★ tier-1 item for its slot (14 of 69 by more than 5). Tier-2 items
  with a tier-1 rival now carry a smaller effect, full where needed and
  half where not: 1.5 behind, 48 of 69 within 2.5. The 33 with no rival
  have none (on them it only buffed the warrior: spread 3.9 at round 12).
  Tewhatewha blow 29 -> 27, parmula to tier 1 (2g), Persian sling 55%,
  tier-3 hold off 14% and sunder 40%. Spread 2.6/2.6/2.6/3.2/3.2.

## Second brainstorm (December 2026)

Ten ideas from every part of the game, not yet ordered. Picks to start
with: the after-fight breakdown (most value for the effort), ascension
(replay value) and save sync (players on several devices).

- [x] **Ascension levels** (M): done (December 2026) as Heroic 1–10
  (`src/data/heroic.js`, README "Heroic levels"): a crown unlocks the next
  level, chosen at the top of the draft; each adds a handicap (dearer
  rerolls and tiers, less gold, smarter and further-ahead rivals, stronger
  champions, a life fewer). Tuned with `npm run sim -- heroic`.
- [x] **Run mutators** (S–M): done (December 2026). Five twists
  (`src/data/mutators.js`): Blood moon (wounds bleed three times as fast),
  Veterans (gear at ★★), Unarmored, Missile duel and Plunder. Rivals and
  champions play by them too. The draft picks one for your own runs; the
  daily rolls one from 7 December 2026; online runs meet ghosts from the
  same twist only. More twists are data: an effect from the list in
  mutators.js, or a new arena with no weight.
- [x] **Rival personalities and nemeses** (M): done (December 2026). Rival
  bots have names and styles (Steady, Hoarder, Gambler, Turtle, Brawler,
  Wildcard; `src/data/rivals.js`). A rival who beats you twice in a run
  becomes your nemesis: they take a seat in your next drafts, a round
  ahead, until you beat them (stats screen: Nemesis; README: Rivals and
  nemeses).
- [x] **Narrow phones clip the shop** (S): done (December 2026). Under
  1000 layout units wide the shop shortens the fight button, the market
  tier button and drops "−1g a round", so the right column fits.
- [x] **Warrior mastery** (M): done (December 2026). XP per warrior from its
  record (fights won, crowns), five levels: badges, a silver and a gold
  tunic trim, and at level 3 an alternate starting kit from another era or
  role for each of the 34 warriors (`src/data/kits.js`, `sim kits`; README:
  Warrior mastery).
- [x] **Historical scenarios** (L): done (December 2026). Six battles,
  three fights each (src/data/scenarios.js, engine/scenario.js, Godot
  "Historical battles" on the title screen): Thermopylae, Gqokli Hill,
  Hastings, Mohi, the fall of Constantinople, La Noche Triste. A fixed kit
  with a few item choices, your tactics, narration before each fight, and
  three stars (win; every fight at the first try; the battle's own goal).
  Isandlwana waits for a British line infantryman; Hastings borrows the
  Varangian until there is an Anglo-Saxon warrior. More battles are data.
- [x] **After-fight breakdown** (S–M): why you won or lost, from the fight
  log. Done (December 2026): the Breakdown tab (Log & stats) already had
  damage by weapon, hits and misses, wounds by location and the decisive
  blow; it now adds a chart of both sides' blood over the fight, the tick
  the winner took the lead for good and the blow that did it, and comebacks
  from 15+ blood behind (report.js swing).
- [x] **Battle damage on the fighters** (M): done (December 2026). Dents and
  holes in armor, torn cloth, wounds that run and drip, shields that crack
  and lose chips of their rim, the loser's weapon and spent bows dropped,
  missed arrows and javelins stuck in the ground. Drawn from the fight's
  events, so a skipped fight shows the same marks (fight_stage.gd).
- [x] **Save sync between devices** (S–M): done (December 2026). Recruited
  warriors, achievements, records and finished daily challenges travel in a
  save code (Online, "Copy this device's save code"; paste it on another
  device to merge). Devices linked with a link code sync on their own
  through the server (`/v1/players/me/save`). Merging never loses anything:
  unions and the higher counts (godot/ui/save_sync.gd).
- [x] **Accessibility and input** (M): done (December 2026). Settings on the
  title screen (godot/ui/settings.gd): a colorblind-safe palette (win/loss
  blue and orange, tiers apart in brightness), interface size 100/115/130%,
  reduced motion (no shake, hit-stop, slow motion, push-in or vibration),
  and controller support (godot/ui/pad.gd): focus moves over the same
  buttons and cards, A/B/Start, and X/Y/LB/RB in the shop and fights.
  Not done: an Android TV listing (banner, leanback) and the TV remote's
  D-pad, which sends keys, not a controller's buttons.
- [x] **Personal stats screen** (S): done (December 2026). "Stats &
  awards" on the title screen, a "Your stats" tab beside the achievements:
  runs, crowns, fights won and rounds reached overall and by warrior, the
  deadliest foes and favorite prey, your record against each champion, the
  gear you buy most and your five best runs (godot/ui/player_stats.gd, kept
  in records.json and carried by save sync).

## Third brainstorm (December 2026)

Ten ideas, not yet ordered. Picks to start with: Settle the debate (the
game's pitch, and most of the engine is already there), share cards (cheap,
and they spread the game) and real-player balance data (the balance numbers
come from bots, which is the biggest known gap).

- [x] **Settle the debate** (S–M): done (6 December 2026) by growing the
  Matchup lab (README: Settle the debate). Sides from kits, round 3/6/9
  drafts or build codes, any battlefield, a verdict with its margin, damage
  by weapon, time at range, comebacks, three fights to watch and a
  `DEBATE-` code, and a share card (see Share cards).
  The Matchup lab already ran the fights in slices; this added the rest.
- [x] **Share cards** (S): done (6 December 2026) for a debate's verdict
  and a run's end (daily, crowned or not): a 1200 x 630 PNG with the
  fighters drawn by the fight stage, the record or split, a square per
  round, and the code, which is copied with it (`ShareCard`). Saved to
  Pictures/Fight or Die (downloaded on the web).
  - [ ] Follow-up: the phone's share sheet (needs an Android plugin), and
    a card for a scenario's stars.
- [ ] **Balance from real players** (M): the server already replays every
  online run, so it can count win rates by warrior, round, item and
  synergy. A small `/v1/stats` endpoint and a `sim` command that sets them
  beside the bot numbers. Real players will find builds the bots don't
  (README, Known gaps).
- [ ] **Weekly bracket** (M): an online event. Everyone who enters in the
  week drafts on the same seed, and on Sunday the server plays the final
  builds as an elimination bracket, with every fight watchable. Reuses
  ghosts, verify.js and fight codes.
- [x] **Fight commentary** (S–M): a line or two of play-by-play over the
  fight stage at the moments the breakdown already finds: first blood, the
  turning point, a shield cracking, a knockdown, a comeback. Short
  templates per event, warrior and weapon names filled in. Off in settings.
  Done: `godot/ui/commentary.gd`, a caption over the stage.
- [ ] **Sandbox in the client** (M): `tools/ai-lab.js` for players. Build
  any loadout for any unlocked warrior, set tactics, and fight any other
  build as often as you like, with the breakdown. Unlocked after a first
  crown so it doesn't replace the run. Shares its fight runner with Settle
  the debate.
- [ ] **Monthly spotlight** (S): one warrior's pool gets a featured item or
  a mutator for the month, and the daily favors them. Data only; gives
  returning players something new without new content.
- [ ] **Fatigue that bites** (M–L): stamina is a minor stat because fights
  last 7–8 ticks (README, Known gaps). Try exhaustion that starts earlier
  and costs accuracy, not only dodge, and see whether stamina gear and the
  +10 stamina passives start to matter. A full rebalance; try it in the lab
  before committing.
- [ ] **Hall of fame** (S): keep your best fights (a crown's final, a
  comeback, a heroic win) by fight code, named and watchable from the stats
  screen. Fight codes are tiny, so this is a list in records.json that save
  sync already carries.
- [x] **Continuous integration** (S): a GitHub Actions workflow that runs
  `npm test`, re-exports the golden fixtures and checks they're unchanged,
  and runs the Godot tests headless. Catches a JS rule change that wasn't
  ported before it reaches a build. Done: `.github/workflows/tests.yml`,
  the JS tests, the Godot suites on Linux and both online end-to-end tests
  against a local server; about 1.5 minutes a push.

## Housekeeping and release

- [x] **Known gaps is stale** (S): README still says the browser version
  lags (the Godot web export fixed that) and that online has no live
  lobbies (they shipped). Update those lines. Done 8 December 2026, with
  the status line (34 warriors, everything online).

- [x] **README refresh** (S): status, the Godot client, all 22 warriors,
  a 2 × 20,000-fight balance snapshot, the iconic-kit and Knight notes, item
  outliers, known gaps.

## Far future

Kept for later; not planned any time soon (December 2026).

- [x] **Replays and share codes** (M): fight codes (`FOD-…`, `src/engine/replay.js`, ported with a golden fixture). Copy fight code after a fight; Watch a fight on the main menu; Watch on each round of the end screen; `npm run sim -- replay --code` for the full log. Web build: see Web version parity.
- [x] **Multiplayer** (L, December 2026; `docs/MULTIPLAYER.md`):
  - Duel a friend: build codes (`DUEL-…`), the same fight from either side.
  - Online runs against ghosts, other players' builds from the same round,
    on a zero-dependency Node server (`server/`) that replays every run from
    its action log (`verify.js`) and pins checked rounds.
  - The daily challenge's leaderboard.
  - [x] Follow-up: host the server. On Fly.io at
    https://fight-or-die.fly.dev, set in the builds (December 2026).
  - [x] Follow-up: live 6-player lobbies (December 2026: polling, not WebSockets; docs/MULTIPLAYER.md).
  - [x] Follow-up: your ghosts' results with fights to watch, link codes
    for another device, the week's online runs (December 2026).
  - [ ] Follow-up: a ranked ladder, and accounts that survive losing every
    device (M).
- [x] **Web version parity** (M): done by exporting the Godot client for the web
  (December 2026) instead of porting its UI to the JS prototype: everything the exe and apk
  have, in a browser. A bundled fallback font for symbols, phone-browser scaling, the
  on-screen keyboard and a Fight or Die splash. README: Web build.
  - [ ] Follow-up: host it somewhere (itch.io, GitHub Pages) when there's a place for it.
- [ ] **Store readiness** (M): release-signed Android build, icons, Play
  Store listing; a Windows installer.

## Streamlining (6 December 2026)

- [x] Notices under the top bar, never over the run's status; gold
  changes close together float as one figure; a slimmer phone bar (the
  game's name goes home).
- [x] Sold offers leave the market grid for one line; the desktop synergy
  list shows those on and one piece away.
- [x] Armory on one page: warriors as a token grid, items as a slot by
  tier table.
- [x] Coaching after a loss: FightInsight findings say what would help,
  and the shop marks offers that answer it ("★ Answers last fight").

## Fourth brainstorm (7 December 2026)

- [x] **War council** (M): done (7 December 2026). 1g once a round
  (`Run.council`, logged and verified) buys 25 quick fights of your build
  against the scouted opponent on this battlefield ("you win 14 of 25, a
  rough read, ±20"); then any offer can be asked about free, on the same
  fights. The fights run in the client (`godot/ui/council.gd`).
- [x] **Spoils of war** (M): done (7 December 2026). Every 2nd regular
  win offers two pieces of the beaten build's gear, any culture, at half
  price (a discovery with prices; `Run.recordResult`'s beaten build).
  Half price, not free: draft bots never fight, so free spoils would be a
  player-only boost. Smart bots taking only affordable gains: crowned 5.1%
  vs 5.5% without, final 13.7% vs 12.9%, 2,000 runs each (noise).
- [x] **Battle supplies** (M): done (7 December 2026). Five 1g supplies
  (src/data/supplies.js), two at most, for the next fight only, unpacked
  for a full refund; some need a ranged weapon, shield or armor. Each is
  worth about +1 to +2 win-rate points (3,000 paired fights). Bots don't
  pack them yet: a small player-only boost. Packing changes your build, so
  the war council can be asked again for free.
- [x] **Alternate grips** (M): done (7 December 2026), for two weapons.
  An item's `grip` is a second profile the fighter carries (fighter.js
  gripWeapon), picked when it's the better weapon at a range; the log
  names it ("Longsword (half-sword)"). Longsword half-sword and poleaxe
  shortened: used in 28% and 12% of their blows, +0.7 and +0.1 win-rate
  points for builds holding them (4,000 paired fights). Tried and dropped:
  estoc (−0.4 to −0.6: the AI takes it into the clinch, where a weapon at
  its best at sword range does worse), zweihänder (never used, −0.7) and
  the dory's sauroter (a sword beats it up close). Spears held short for
  every spear would shift most cultures at once; not done.
- [x] **Weather forecast and gear** (S–M): done (7 December 2026). The
  shop shows next round's battlefield (it's fixed by the seed, so this is
  UI only). Weather gear as battle supplies with an `arena`: Oilcloth and
  wax (rain), Hobnailed boots (mud), Full waterskins (desert heat), 1g,
  packed only for a fight on that battlefield and working only there:
  each about +2 win-rate points in its weather (3,000 paired fights). The
  battlefield line names the gear for it.
- [x] **Run contracts** (S–M): done (7 December 2026). Each run draws
  one of six goals from its seed (src/data/contracts.js): Cold steel,
  Plain soldiering, Iron will, On a roll, Take what comes, Period piece.
  The shop shows it and how it stands; the run's end pays 3–5 mastery XP
  into the warrior's record (contractXp), which syncs like the rest. A
  goal that forbids something counts until the wins are reached. UI
  layer only: no rules, not in the stamp, no server change.
- [x] **Collection codex** (S): done (7 December 2026). Every item you
  fight with is marked ○ fought with, ✓ won with or ★ crowned with
  (godot/ui/codex.gd, stats.codex, merged by the higher level). The
  Armory shows the marks on its tiles, the culture's progress in its
  header and a gold edge on complete cultures. Win with every item of a
  culture: +5 mastery XP for that warrior (record codexXp, paid once by
  Codex.settle, also after a merge). UI only, not in the stamp.
- [x] **Build planner** (S): done (7 December 2026). In the Armory, Add
  to plan (one item a gear slot, trainings up to the run's limit); also
  from a selected offer or equipped item. Planned items get a blue ◆ edge;
  offers are marked Planned, and the market says what's still to buy, its
  price, and which items need a later tier. Saved in plans.json (UI only:
  no rules, no server). Also fixed: three narrow discovery cards on a
  wide window broke names mid-word; the name now goes under the icon.
- [x] **Fight replay timeline** (S–M): done (7 December 2026). A bar
  under the stage (godot/ui/widgets/fight_timeline.gd): marks for blows
  that wound badly, knock down or stun, and the death (side a above the
  line, side b below), and a ★ where the winner took the lead for good
  ("The comeback" if they'd been behind). Click or drag to jump; the
  screen rebuilds from that tick (FightStage.snap_to up_to_t). On a first
  watch only the marks already played show, and no ★.
- [x] **Colorblind-safe results** (S): done (7 December 2026). The
  blue/orange palette was already in Settings (Colorblind-safe). Added:
  lives drawn as hearts (the phone's bar has no labels), ✓ ✗ – in the
  share card's squares, and 🟦🟧 in a copied daily result with that
  palette. Every other result already had words or ✓.

## Fifth brainstorm (7 December 2026)

In the order we'd take them.

- [x] **Phone layout check** (S): done (7 December 2026).
  godot/tests/layout_check.gd, a suite of run_golden (`--only=layout`):
  14 screens and states at a short phone (1150×470 px, about 920×376
  units), a 16:9 phone and the 1280×720 desktop; it fails on any control
  past the window's edge outside a scroll or clip, and on scrolling in
  the draft. Main.fake_phone fakes the phone. It found three: the phone
  fight's page 6 units too tall, and the desktop end screen and Lab
  running off the bottom at 1280×720 (now scrolling, buttons pinned).
- [x] **Status icons on the health bars** (S): done (7 December 2026).
  Beside each fighter's stance: a drop with the blood bled that tick, a
  star for losing the next action (staggered, knocked down, netted,
  thrown), an arm or leg crossed out (wound level 3), a spent arrow, an
  empty stamina bar (exhausted). Read from the events
  (godot/ui/fight_status.gd), drawn by godot/ui/widgets/status_icons.gd;
  hover for what each means. UI only.
- [x] **Undo a purchase** (S): done (7 December 2026). `Run.undoBuy`
  (logged, in verify.js ACTIONS; the replay now keeps a log like the
  client) takes the last purchase back for its full price: each buy keeps
  a snapshot (gold, loadout, perks, relics, shop, discoveries) in
  `run.undo`, and any action but another buy or a tactic settles them.
  Logged runs only, so bots keep none. Undo button by Reroll (the phone's
  market bar), key Z. RULES joined the rules stamp (now 1d3hl7j).
- [x] **Compare with what you have** (S): done (7 December 2026). An
  offer that replaces or upgrades something shows it stat by stat
  (godot/ui/compare.gd): ranges, attacks, accuracy, speed, stamina,
  shots, stopping power, coverage, block, weight, the better side green.
  In the item card as a table, and in the offer's tooltip as lines.
  Phones got tooltips at last: hold a finger on anything with one
  (godot/ui/widgets/hold_tip.gd); the lift doesn't tap.
- [x] **Phone vibration** (S): done (7 December 2026). Blows, knockdowns
  and deaths already buzzed, but only with the sound on and never in a
  phone's browser. Now godot/ui/haptics.gd: its own setting
  (Settings.vibration, in the Settings dialog on touch devices), phone
  browsers too (navigator.vibrate), at 4x only the big ones, and the
  verdict: two taps for a win, a long buzz for a loss.
- [x] **What would have won** (S–M): done (7 December 2026). After a
  loss or a draw in a run, a button on the result card
  (godot/ui/what_if.gd): the fight's opponent and battlefield, 32
  rematches as you fought it, then 32 each with one change: every other
  tactic choice and the four gear swaps from your market that GearValue
  rates best (about 13 versions, 400 fights, a few seconds). Every
  version plays the same seeds; the ones that win at least 4 more of
  the 32 are shown, best three, "Buy Kabuto: 41% (was 16%)". Asking
  stops the countdown to the shop. UI only.
- [x] **Tactics presets** (S): done (7 December 2026). Three slots a
  warrior (godot/ui/tactic_presets.gd), kept on the device with the
  build plans (plans.json "presets"). Atop the shop's tactics: a tap on
  a full slot sets range, target, tempo and Plan B by the logged
  setTactic/setSwitch actions, only what differs; a tap on an empty one
  saves the current tactics there; Save… replaces any. The one in use
  is lit. No new action, so no server change.
- [x] **Your best run as a champion** (S–M): done (7 December 2026), as a
  ghost rather than a champion: champions are rules the server replays,
  ghosts are what it serves. In an online run, rounds 4–9 but a
  champion's, an 8% chance a round, once a run (server selfGhost), the
  ghost is your own best crowned run's build from that round, any rules
  version's that still decodes, none with a mutator: "Your Knight of 12
  March" (the day that run began). The shop and scout say it's your best
  run, the Fight button "Fight your Knight of 12 March", the result "You
  beat your best run." No ghost news to yourself. Offline runs have no
  ghosts, so not there.
- [x] **Friend challenges** (M): done (7 December 2026). Challenges on
  the main menu (K): send your run's build as a six-letter code
  (FOD-CH-…), a friend answers it with theirs, and the server plays the
  fight and keeps it (server/app.js, challenge_answers). The friend sees
  the warrior and gear, not the tactics, and only their first answer
  counts. Answers come back with the ghost news (toast, "1 new", Watch).
  docs/MULTIPLAYER.md, Friend challenges; online_e2e.gd covers it end to
  end.
- [x] **Battle cry** (M–L): done (7 December 2026). BATTLE_CRIES
  (src/data/tactics.js): "Press!" (press in, relentless, +20 stamina,
  +10% accuracy) and "Fall back!" (hold distance, patient, +25 stamina,
  10% harder to hit), for 2 ticks. build.cry = {t, kind} is a fight
  input: the fight up to tick t is the fight without it (a clone for the
  AI's look-ahead knows no cry to come). Run.battleCry is a logged action
  (verify ACTIONS; refused in a live lobby's claim), spent by the fight;
  fight codes carry it in a tenth field, build codes (ghosts) never.
  Fights are now recorded when they're over on screen (Main.settle_fight)
  and the run is marked fighting meanwhile, recorded as it stands when
  left or on the next start. The cry shows only at the furthest tick
  seen, so the timeline can't be used to look ahead. Over 300 drafted
  fights a cry moves the result a few points either way by its timing
  (pressing early loses, falling back early and pressing late win); a
  modified client could try every tick, which nothing on the server can
  tell from a well-timed cry.

## Sixth brainstorm (7 December 2026)

History first, then playing with others, then new ways to play. In the
order we'd take them.

- [x] **Warrior chronicles** (M, mostly writing): done (7 December 2026).
  src/data/chronicles.js: for each of the 34 warriors who they were, how
  they fought, a myth set against the history, where the game takes
  liberties, and three facts (about 7,000 words, outside the rules stamp,
  exported to godot/data/chronicles.json). Chapters (CHRONICLE_RULES):
  Who they were open to all, How they fought at mastery 1, Their champion
  (the champion's note) at 2, Myth and history at 3; the end screen says
  when a level opens one. godot/ui/chronicle.gd shows it in a dialog from
  the Warriors screen (button, key C). The VS card gives one of the
  opponent's facts, picked by the fight's seed, and stays on a little
  longer for it; the fact also heads the fight log. Checked by
  test/chronicles.test.js and the UI smoke test. Worth a second look by
  someone with sources to hand, being the least certain: Moro armor of
  carabao horn; a Comanche shield turning a musket ball; Joseph Brant
  meeting George III in 1776; Nawi dying in 1979; some 5,000 soldiers
  after Geronimo's band; the mehter as the oldest military band. Claims
  resting on tradition already say so ("is said to", "tradition says").
- [x] **Real rivalries** (S–M): done (7 December 2026).
  src/data/rivalries.js: 26 pairs whose peoples fought, each with one
  battle, who won it and a story that fits the VS card (Plataea, Alesia,
  Spartacus, Edessa, Ain Jalut, Hakata Bay, Legnica, Mansurah, Domažlice,
  Varna, Pavia, Dyrrhachium, Marj Dabiq, Vienna, Chaldiran, Wayna Daga,
  Haengju, Pyongyang, Cajamarca and more). Pairs whose eras don't meet
  are left out (the New Kingdom Egyptian against Ethiopia in 1876, the
  Highlander against the Knight). Zulu, Māori, Agojie, Tlingit, Hawaiian,
  Haudenosaunee, Viking and Highlander have none: their enemies aren't in
  the roster. The VS card tells the battle and what a win would make of
  it, and stays up 2.4 s longer; the log opens with it; the result says
  whether history repeated. The chronicle lists each warrior's battles
  (Met in battle, open to all). Achievements: History repeats and Rewrite
  history; bot players earn each in about 10% of runs, every career
  both, a median of 4 to 6 runs in. Text only, outside the rules stamp.
  Checked by test/rivalries.test.js, the golden achievement cases and the
  UI smoke test (a real first-round fight with a rival).
- [x] **Duel customs** (M–L): real dueling traditions as fight rules,
  each with a history card. Twists, in the daily and in challenges. Rules
  changes: JS first, fixtures, port, deploy. Done (8 December 2026).
  - [x] Step 1, trial by combat and to first blood: done (7 December
    2026). src/data/customs.js; combat.js ends a fight by a custom with
    the loser out alive (`dead`, cause `yielded` or `first blood`; the
    tick snapshot says `out`), and the run twists of the same names bring
    one to every fight of a run, rivals' and champions' included
    (arena.js fightRulesForRun). Fight codes carry it (an eleventh
    field). Trial by combat: brought to 30 blood or less, a fighter
    yields; about 60% of fights end so, a little shorter, warrior spread
    as usual. To first blood: an arm or leg put out of use loses
    (wound level 3); at level 2 the first good hit ended most fights in
    under 3 ticks and the Hawaiian Koa and Agojie fell to 21–37%, so 3
    it is: about half end by it, spread as usual. The daily deals twists
    like a deck from 8 December (each once a week, never twice running;
    days before keep their draw). The stage shows a yield (weapon thrown
    down, on the knees) and first blood (hurt, weapon lowered), the bars
    say Yielded or First blood, the timeline marks the blow, the header
    a chip with the rule, and the run's first fight a history card.
    Checked by test/customs.test.js, golden fights, replays and dailies,
    and the UI smoke test.
  - [x] Step 2a, the holmgang: done (8 December 2026). No one gives
    ground: once the fight has closed to a range, neither can step back
    out of it (combat.js `minBand`, raised after each tick's moves; the
    fight AI plans within it), though a clinch can still be broken. A
    fighter with a shield has three: every miss with it in play lands on
    it, and one splits at 10 power for every kg it weighs (no shield
    left, formulas.js `shieldUsable` is false). It opens at the usual
    range: started at sword range with no stepping back (the cloak), the
    warriors spread over 10.5 points (clinch fighters 7 in 10, archers 3
    in 10, with their bows or without); opening as usual, 3.4, none
    moved more than 6. In the daily from 15 December: the deck starts
    over with it in, 8 days a round, never the same twist twice running
    across the join. The stage throws splinters and says "Shield split,
    2 left"; the bars show the shields left. Checked by
    test/customs.test.js, the golden fights (split, split:last), replays
    and dailies, and the UI smoke test.
  - [x] Step 2b, the munus: done (8 December 2026). A crowd keeps a
    favor for each fighter (0 to 100; combat.js `favor`, `cheer`): +1 a
    point of damage dealt, +6 a blow swung at sword range or in the
    clinch, −10 a step back, −5 a guard. Brought to 30 blood, a fighter
    appeals: favor 50 or more spares them (`missio`, out alive), else
    they die (`iugula`); a 'crowd' event marks each turn of the crowd.
    The appeal is at the trial's line, so the fights are the trial's
    (winners and lengths, checked); about a third of appeals are spared
    (27% hold/patient, 44% press/relentless). A spared loss costs the
    player no life (run.js recordResult reads the method, so verify.js
    replays it as is): a smart bot is crowned 8.1% against 5.6% (final
    19.5% against 13.5%; runs 13.2 rounds against 11.8). In the daily
    from 22 December, 9 days a round. The stage: a laurel wreath by the
    bars (the favor, gold once it would spare), "The crowd roars!" and
    "Jeers", "Missio!" on the knees, "Iugula!" and a fall; the result
    says a spared loss cost no life. Callouts now keep clear of each
    other (the other fighter's, the top of a short stage); a rounding
    error that could hang the stage stacking two callouts is gone.
    Checked by test/customs.test.js, the golden fights (crowd:with,
    crowd:from, missio, iugula), runs (a spared loss keeps its life),
    replays and dailies, and the UI smoke test.
  - [x] Step 3, customs in friend challenges: done (8 December 2026). The
    sender picks the rules in the Challenges dialog (as usual, or any
    custom; it starts on the run twist's), `POST /v1/challenges` takes
    `custom`, the server keeps it (`challenges.custom`, added to older
    databases on start) and fights the answer by it, and the friend sees
    "Rules: Holmgang. …" before answering; the copied message names them.
    Checked by test/server.test.js (a challenge's custom, a bad one, none;
    the column added to an old database) and online_e2e.gd (a holmgang
    challenge, answered and fought by it).
- [x] **Era drafts** (S–M): drafts from one age or region, with that age's
  gear only (no plate in the Bronze Age): Bronze and Iron (Egyptian,
  Spartan, Persian, Celt, Legionary, Gladiator), the Americas, the
  Gunpowder Age, the Pacific. A weekly rotation; shows at a glance who
  could really have met.
  Done as five twists (`era-ancient`, `era-medieval`, `era-americas`,
  `era-gunpowder`, `era-pacific`; `src/data/eras.js`, effect `era`), so
  the draft-screen picker, the daily deck (from 31 December), the
  server's checks and ghost pools by twist all carry them. `createDraft`
  takes the mutator: the era's warriors only, all open, an off-era
  nemesis dropped; `championsForRun` and `opponentFor` keep to the era;
  the shop needs nothing (own culture's gear). The Godot draft screen
  draws the draft again when the twist's era changes (`_redraw_draft`).
  The Middle Ages got a medieval era too. Checked by test/eras.test.js,
  the runs.json mutator fixtures and ui_smoke `_check_era`; spreads in
  the README. Not done: an era combined with another twist (a twist is
  one at a time), and a weekly rotation beyond the daily deck.
- [x] **A better end screen, and watching the lobby play on** (M):
  the end screen shows your warrior in their final kit, the run's story,
  highlights (best win, the end, the hardest foe; each to watch) and the
  rewards in one panel; a nemesis made in the run shows there, not as a
  toast. Solo runs' rivals fight on after yours ends
  (`src/engine/playon.js`, `godot/engine/playon.gd`,
  `godot/ui/screens/lobby.gd`), a round at a time with results hidden
  until watched or shown. Checked by test/playon.test.js, the runs.json
  playOn cases and ui_smoke `_check_play_on`.
- [x] **Watch a live lobby after you're out** (M): a live run that ends
  stays in its lobby as a spectator: the remaining players' fights each
  round, to watch, and the table until a winner. The server keeps each
  checked fight on the lobby (`recordLobbyFights`; verify.js fights carry
  the opponent's build and side), lists them in the lobby view and gives a
  round's codes (`GET /v1/lobbies/:code/fights/:round`). The lobby screen
  has a live mode (Main.open_live_watch). Checked by test/lobby.test.js
  and live_e2e.gd (a finished player watches, a fight plays as listed).
- [ ] **Teams of two** (L): live lobbies of 12, six teams of two drafting
  in snake order. Each round two duels side by side: 2–0 wins, 1–1 goes
  to the team with more blood left. A shared purse (gold or an item to
  your partner, logged actions), team synergies across both builds (one
  ranged and one shield; historical allies such as Ming and Joseon), and
  quick pings ("going heavy"). A solo version with an AI partner plays
  offline. Later, a relay: the winner stays in with their wounds (the
  engine piece Last stand needs too).
  Decided 8 December 2026: two duels a round (2–0 wins, 1–1 on blood
  left), everyone fights every round. Before each round you see the other
  pair and choose who fights whom. First an offline **Duo run**: you and
  an AI partner from the draft against bot pairs, shared lives, no server.
  Online after that: 8-seat live lobbies (four pairs, bots in empty seats,
  a team code to join with a friend), not 12. Gifts between partners wait:
  the server checks each run alone, and gifts tie two runs together. Two
  fights a round are shown one after the other, not side by side (phones).
  Shipped 8 December 2026: the offline **Duo run** (README, Duo run): six
  warriors offered, yours then your partner's; each round's pair (a
  champion in their rounds, who's yours), whom you face chosen in the
  shop; your duel, then your partner's, then the round's result; one run
  for both (lives, wins, spoils). Ported with golden runs and a smoke
  test that plays one to its end. Choosing well is worth about 25 points
  (53% blind, 78% with the better pick).
  Shipped 8 December 2026 too: **Duo lobbies**, live (docs/MULTIPLAYER.md,
  Duo lobbies): eight seats as four pairs, Sit here beside a friend, bots
  in empty seats; the pairs meet in a round robin and take turns choosing
  the matchup; everyone shops on one clock and all four runs of a meeting
  replay the same two duels. Server replays each run from what it served.
  Tests: test/duo.test.js, test/lobby.test.js, golden Duo lobby runs, and
  godot/tests/duo_e2e.gd (three clients, partners, choices, checks).
  Team synergies shipped too (README, Duo run): Shield and bow, Hammer and
  anvil, Old allies, sized by `npm run sim -- teams`; both pairs earn
  theirs. Their e2e run caught a client duel without them and partners
  drawing different champions in a Duo lobby; both fixed and tested.
  Gifts shipped too: one a round, up to 10 gold or a slot's gear, reaching
  the partner's next shop (gear as a free pick keeping its stars); the AI
  partner's draft takes them; in Duo lobbies served by the server from the
  sender's checked run (docs/MULTIPLAYER.md). Not yet simmed: whether
  feeding one partner pays.
  Quick pings shipped too: ten fixed lines between partners in a Duo
  lobby (no free text), Say… in the shop, toasts and the pair's last two.
  The relay shipped 8 December 2026 for the offline Duo run (README, Duo
  run): one duel at a time, the winner staying in with its wounds; you
  choose who leads; a champion leads its pair. The relay in Duo lobbies
  shipped the same day: a lobby-wide format chosen at creation, each pair
  choosing its lead in secret, the server serving both with the round.
- [x] **Pick the winner** (S–M): a daily mini-game: two real builds from
  the ghost pool, call the winner and how (kill, bleed-out, on points),
  then watch. Streaks and a predictors' board. In live lobbies, players
  who are out or waiting call the other fights.
  Done: calls while watching a lobby (the solo lobby playing on, a live
  lobby after your run), scored when results show, kept in stats
  (`godot/ui/calls.gd`); the daily of five ghost-pool fights with a
  callers' board, today's and all time (`server/picks.js`,
  `godot/ui/screens/picks.gd`); calls by live players waiting for a round
  (the live view's `next`).
- [ ] **Heraldry** (M): your own shield device and banner from each
  culture's tradition (coats of arms, mon, painted Viking shields, legion
  emblems), shown on your fighter, your ghosts, in lobbies and on
  challenges. Cosmetic; pieces earned by mastery and achievements.
- [x] **Horses** (L): a mount slot for those who fought mounted (Mongol,
  Comanche, Mamluk, Knight, Samurai, Conquistador): faster closing and
  opening of range, shooting from the saddle, a lance charge on the first
  close. The horse has its own blood; wound it badly and the rider is
  thrown. Spears and pikes get their historical edge. The biggest rules
  change here: sim it before shipping.
  Decided 8 December 2026: **charge only**, not a horse with its own blood.
  Lab done (`src/data/mounts.js`, the engine's charge, `npm run sim --
  horses`; dormant: no market sells a horse, so no fight or fixture
  changes). A rider opens mounted and fights from the saddle, harder to
  hit with missiles, until their horse's charge tick, known to both sides:
  tick 1 for the Knight's destrier, the Mamluk's Arabian and the
  Conquistador's jennet, 2 for the Samurai's Kiso horse, 3 for the Mongol
  and Comanche horse archers. Then they charge (one surer, harder blow, to
  polearm range with a polearm or sword range with a main weapon, with a
  chance to knock down) or get down at no cost. A foot fighter on guard
  with a polearm braces: 30% the horse shies and the rider is thrown.
  Results, 1,000 drafted builds per rider × 4 fights with and without the
  horse, rounds 3/6/9, points of win rate: destrier +13.9/+5.2/+3.1,
  Arabian +9.9/+4.7/+8.0, jennet +7.5/+2.4/+4.6, steppe pony +5.0/+3.8/+4.0,
  war pony +3.6/+3.8/+3.2, Kiso horse +7.8/+5.3/+5.0. About a main
  weapon's worth from round 6 (README: +4.4 and +3.3). 15–28% of charges
  braced, 40–58% land, 5–15% knock down, 2–11% kill; fights 0.1–1 tick
  shorter. Polearms are the answer: against a foe without one, a horse is
  worth +12 to +30. Round 3 runs high because the lab's horse is free.
  Shipped 8 December 2026: training in each rider's pool (destrier and
  Arabian tier 3, 6g; jennet and Kiso horse tier 2, 5g; the two ponies tier
  2, 4g), priced from `npm run sim -- items` against each rider's other
  training. The war pony was weak (+2.8 at round 9) and got surer and
  harder to hit. Ported (golden fights for every horse, a `mounted` flag in
  the trace), drawn (a horse per warrior, the charge, the throw, the horse
  trotting off), in the log and commentary. Bot drafts: the Knight about +3
  from round 6, the Comanche −5 to −7 at round 9 (README, Known gaps).
  Later, maybe: more riders (Persian, Rajput, Joseon, Akali, Apache), a
  horse in the shop preview, bots that value a horse by their build.
- [x] **Last stand** (M): hold the pass on one life against foe after foe,
  no market: wounds carry over (a little heals between), and after each
  win you may take one item from the fallen. How far you get is the
  score, on a daily board with the same foes for everyone. Needs fights
  that start with wounds, as a relay of Teams of two would.
  Done 8 December 2026 (README, Last stand): the day's warrior for
  everyone (warriors average 2.7 to 7.2 foes, so a free pick would rank
  warriors rather than players), a round-10 draft, foes ramping from round 1;
  fights can start short of blood (`build.blood`, in fight codes too);
  the board is `/v1/stand/:date`. Waits: maybe a stand-only shop of
  healing between fights.
- [x] **Your run as a chronicle** (S–M): at a run's end, a short account of
  it in the style of the warrior's culture (a Norse saga, Roman annals, a
  Japanese war tale), from the run's real moments (first blood, the
  nemesis, a comeback, the crown) by templates, no AI. Shareable as text
  or an image card. Done: `godot/ui/run_tale.gd`, six voices, on the end
  screen with Copy and Share as a card.
