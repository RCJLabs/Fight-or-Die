# Fight or Die

Historical-warrior 1v1 loadout auto-battler. You pick a warrior, buy gear between rounds and set tactics, and the fighters duel on their own. The game is a browser prototype in plain ES modules (phase 2 plus an AI rework). **A Godot 4 port is starting. Read `docs/GODOT_PORT.md` before any port work.** `README.md` has the game rules, the AI design, the balance snapshot and the known gaps.

## Commands (Node 20+, no dependencies)

```sh
npm test                 # engine, economy, determinism, single-file build, Godot fixture freshness
npm run serve            # http://localhost:8080
npm run sim -- drafts --rounds 3,6,9 -n 4000     # balance report
npm run sim -- fight --a viking --b aztec        # one fight with full log
node tools/ai-lab.js duel --tune '{"horizon":3}' # AI A/B test
npm run build:single     # dist/fight-or-die.html, playable from file://
npm run export:godot     # regenerate godot/data and godot/tests/golden from the JS engine
npm run server           # online server on :8787 (Node 22.13+, docs/MULTIPLAYER.md)
```

## Rules for this repo

- **Name and branding:** the game is "Fight or Die". Never use the *Deadliest Warrior* name, logo or look.
- **Determinism is a feature.** `(buildA, buildB, seed)` must fully determine a fight.
  - No `Math.random`, `Date` or wall clock in `src/engine/`. All randomness goes through `createRng(seed)`.
  - Replays, share links and future server-side validation depend on this.
- **The engine is pure.** `src/engine/` never touches the DOM or the scene tree, so it runs headless in Node (and in Godot) for tests and simulations.
- **Tunable numbers live in `src/data/`.**
  - Each item has a historical `note`. When an item takes a liberty with history, the note says so.
- **No dependencies, no build step for the web version.** Adding an npm package needs the owner's OK.
- **Balance claims need numbers.** Use `npm run sim -- drafts -n 4000`.
  - A warrior's score is ±3 points of noise; a single matchup cell is ±10. Don't tune off one cell.
  - AI changes are judged by `tools/ai-lab.js duel` (both seatings, same builds), not by reading fights.
- **Runs keep an action log** (`run.js` `note`, `Run._note`) that the server replays (`verify.js`). A new player action that changes a run must be logged and added to `verify.js` ACTIONS, or online runs that use it fail their checks.
- **Rules or data changes during the Godot port:** make them in JS first, run `npm run export:godot`, commit the regenerated fixtures, then port the change.
  - `npm test` fails if the fixtures are stale.

## Git

The only branch on GitHub is `ccr-20137081-0xvzqn`. Do new work on a branch off it (e.g. `godot-port`).
