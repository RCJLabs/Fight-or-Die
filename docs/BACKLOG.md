# Backlog

Ideas from the December 2026 brainstorm, roughly in the order we plan to
take them. Effort: S = under a day, M = a couple of days, L = a week or more.
Rule and data changes still go JS first, then `npm run export:godot`, then
the Godot port (see CLAUDE.md).

## Recommended first

- [x] **Arenas and conditions** (M): open field, rain, mud, forest, night
  and desert heat, drawn from the run seed from round 2 and shown in the
  shop. At round 6 they move warriors by up to about 9 points.
  - [ ] Follow-up: rival bots shop for the battlefield (they don't yet).
- [x] **Armory / codex screen** (S): every item by culture, with stats,
  historical note, kit and synergy membership, drawn on its warrior (Godot).
- [x] **Music that rises with the fight** (S): the fight tracks' calmer
  versions play in sync and crossfade up as the fighters close in and bleed.
  Rebuild the audio folder (tools/import_audio.gd) to get the new layers.
- [x] **Daily challenge** (S–M): one draft seed per local date, one try a
  day, a streak, and a copyable result (Godot).
  - [ ] Follow-up: a leaderboard (needs a backend).
- [x] **Fighter portraits** (S–M): tokens 28 px and up show the warrior in
  their historical kit, drawn once by the fight-stage renderer (Godot).

## Gameplay depth

- [ ] **Events between rounds** (M): a smith, a lingering wound, a veteran
  teaching a perk cheaply.
- [ ] **Conditional tactics** (M): "if below 40% health, defend"; "close
  in once their ammo is gone".
- [ ] **Final champion fight** (M): a boss build to end a run.
- [ ] **Fix the leg-targeting trap** (S): legs win 43–45%, arms 55%.
- [ ] **Two-ply fight AI** (L): baits and feints.

## Progression

- [ ] **Unlocks** (M): start with about 12 warriors, unlock the rest.
- [ ] **Achievements** (S–M).
- [ ] **Replays and share codes** (M): fights are deterministic.
- [ ] **Async PvP ghosts** (L): needs a backend.

## Presentation and feel

- [ ] **Fight juice** (S): slow motion on the killing blow, screen shake on
  heavy hits, phone vibration.
- [ ] **Battlefield ambience** (S): wind, distant battle, an arena crowd.
- [ ] **First-run tutorial** (M).
- [ ] **Fight speed and skip on phones** (S): review the controls.

## Content

- [ ] **More armor for thin pools** (S–M): several warriors lack arm or leg
  armor, a known late-game weakness.
- [ ] **Second wave of warriors** (L): e.g. Varangian, Shaolin, Swiss
  pikeman.

## Housekeeping and release

- [ ] **README refresh** (S): sound is in, the Knight notes are stale.
- [ ] **Web version parity** (M): music, the armory, the daily challenge and
  portraits for the browser build.
- [ ] **Store readiness** (M): release-signed Android build, icons, Play
  Store listing; a Windows installer.
